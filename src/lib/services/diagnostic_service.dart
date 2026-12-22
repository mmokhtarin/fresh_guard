import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/cold_room.dart';
import '../models/diagnostic_report.dart';
import '../models/telemetry_reading.dart';
import 'local_heuristic_engine.dart';

abstract class IDiagnosticService {
  Future<DiagnosticReport> requestDiagnosis(
    TelemetryReading reading,
    ColdRoom room,
    int breachMinutes,
  );
}

/// Manages HTTP calls to the Cloudflare Worker AI proxy with caching,
/// rate-limiting, PII stripping, and automatic offline fallback.
/// Associated Requirements: FR-AI-01, FR-AI-02, FR-AI-03, NFR-AI-01 to NFR-AI-04
class DiagnosticService implements IDiagnosticService {
  static const String defaultProxyUrl =
      'https://freshguard-ai-proxy.byte67-freshguard.workers.dev/diagnose';
  static const Duration requestTimeout = Duration(seconds: 5);
  static const int maxRequestsPerWindow = 5;
  static const int rateLimitWindowMs = 10 * 60 * 1000; // 10 minutes
  static const int cacheTtlMs = 5 * 60 * 1000; // 5 minutes

  final http.Client _client;
  final LocalHeuristicEngine _fallbackEngine;
  final String proxyUrl;
  final Future<SharedPreferences> Function() _prefsFactory;

  DiagnosticService({
    http.Client? client,
    LocalHeuristicEngine? fallbackEngine,
    this.proxyUrl = defaultProxyUrl,
    Future<SharedPreferences> Function()? prefsFactory,
  })  : _client = client ?? http.Client(),
        _fallbackEngine = fallbackEngine ?? const LocalHeuristicEngine(),
        _prefsFactory = prefsFactory ?? SharedPreferences.getInstance;

  @override
  Future<DiagnosticReport> requestDiagnosis(
    TelemetryReading reading,
    ColdRoom room,
    int breachMinutes,
  ) async {
    final prefs = await _prefsFactory();
    final now = DateTime.now().millisecondsSinceEpoch;

    // 1. Check 5-minute cache first (FR-AI-02)
    final cacheKey = _buildCacheKey(room.roomId, reading);
    final cachedJson = prefs.getString(cacheKey);
    final cachedAt = prefs.getInt('${cacheKey}_time') ?? 0;

    if (cachedJson != null && (now - cachedAt) < cacheTtlMs) {
      try {
        final decoded = jsonDecode(cachedJson) as Map<String, dynamic>;
        return DiagnosticReport.fromJson(decoded, isCached: true);
      } catch (_) {
        // Ignore corrupted cache entry and proceed
      }
    }

    // 2. Check Rate Limiter: max 5 requests per 10 minutes per room (FR-AI-02)
    final rateKey = 'ai_request_log_${room.roomId}';
    final existingLogs = prefs.getStringList(rateKey) ?? <String>[];
    final activeWindowLogs = existingLogs.where((ts) {
      final parsed = int.tryParse(ts);
      return parsed != null && (now - parsed) < rateLimitWindowMs;
    }).toList();

    if (activeWindowLogs.length >= maxRequestsPerWindow) {
      return _fallbackEngine.evaluateOffline(reading, room);
    }

    // 3. Build anonymized multi-sensor payload (PII Stripping - NFR-AI-04)
    final payload = <String, dynamic>{
      'temperature_celsius': reading.temperatureCelsius,
      'humidity_rh': reading.humidityRh,
      'ethylene_ppm': reading.ethylenePpm,
      'ammonia_ppm': reading.ammoniaPpm,
      'compressor_duty_cycle_pct': reading.compressorDutyCyclePct,
      'target_storage_type': room.targetStorageType,
      'duration_of_breach_minutes': breachMinutes,
    };

    try {
      activeWindowLogs.add(now.toString());
      await prefs.setStringList(rateKey, activeWindowLogs);

      final response = await _client
          .post(
            Uri.parse(proxyUrl),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(payload),
          )
          .timeout(requestTimeout);

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body) as Map<String, dynamic>;
        final report = DiagnosticReport.fromJson(decoded);

        await prefs.setString(cacheKey, response.body);
        await prefs.setInt('${cacheKey}_time', now);

        return report;
      }

      // Non-200 response -> cut over to local fallback (FR-AI-03)
      return _fallbackEngine.evaluateOffline(reading, room);
    } catch (_) {
      // Network failure, >5.0s timeout, or malformed JSON -> local fallback (<200ms)
      return _fallbackEngine.evaluateOffline(reading, room);
    }
  }

  String _buildCacheKey(String roomId, TelemetryReading reading) {
    final t = reading.temperatureCelsius?.toStringAsFixed(1) ?? 'na';
    final h = reading.humidityRh?.toStringAsFixed(1) ?? 'na';
    final e = reading.ethylenePpm?.toStringAsFixed(1) ?? 'na';
    final a = reading.ammoniaPpm?.toStringAsFixed(1) ?? 'na';
    return 'diag_cache_${roomId}_${t}_${h}_${e}_$a';
  }
}
