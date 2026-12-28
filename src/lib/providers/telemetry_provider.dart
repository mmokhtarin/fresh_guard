// Requirements: FR-04, FR-05, FR-06, NFR-01, NFR-04, NFR-SUS-01, NFR-SUS-04
// Business Rules: BR-02
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../core/constants/app_constants.dart';
import '../models/cold_room.dart';
import '../models/telemetry_reading.dart';
import '../repositories/telemetry_repository.dart';

/// Zone stability levels defined by BR-02.
enum ZoneStatus { normal, warning, critical }

/// Hook called on every incoming reading so [IncidentProvider.evaluateBreach]
/// can open, update, and auto-resolve incidents (FR-07 to FR-09).
typedef TelemetryReadingCallback = FutureOr<void> Function(
  TelemetryReading reading,
  ColdRoom room,
);

/// Streams live single-room telemetry, evaluates BR-02 status badges, flags
/// sustained compressor duty-cycle anomalies (SDG 7.3), and writes simulated
/// test scenarios (FR-04 to FR-06, NFR-SUS-01).
class TelemetryProvider extends ChangeNotifier {
  final ITelemetryRepository _repo;
  final DateTime Function() _clock;

  /// Wire in main.dart: `telemetry.onReadingEvaluated = incident.evaluateBreach`.
  TelemetryReadingCallback? onReadingEvaluated;

  String? _activeRoomId;
  ColdRoom? _activeRoom;
  TelemetryReading? _latestReading;
  ZoneStatus _zoneStatus = ZoneStatus.normal;
  bool _hasCompressorAnomaly = false;
  int _sustainedHighDutyMinutes = 0;
  DateTime? _highDutyCycleStartedAt;
  bool _isOfflineMode = false;
  bool _isLoading = false;
  String? _errorMessage;
  String? _lastEvaluatedReadingId;
  DateTime? _lastEvaluatedTimestamp;
  bool _disposed = false;
  StreamSubscription<TelemetryReading?>? _subscription;

  TelemetryProvider(
    this._repo, {
    this.onReadingEvaluated,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  /// Currently subscribed cold room ID, or `null` if none selected.
  String? get activeRoomId => _activeRoomId;

  /// Active cold room configuration used for BR-02 and duty-cycle evaluation.
  ColdRoom? get activeRoom => _activeRoom;

  /// Most recent telemetry packet received for [activeRoomId].
  TelemetryReading? get latestReading => _latestReading;

  /// Overall zone stability classification across all 4 sensors (BR-02).
  ZoneStatus get zoneStatus => _zoneStatus;

  /// True when compressor duty cycle exceeds baseline + 15% for >= 10 minutes (SDG 7.3).
  bool get hasCompressorAnomaly => _hasCompressorAnomaly;

  /// Elapsed sustained minutes above the compressor anomaly threshold.
  int get sustainedHighDutyMinutes => _sustainedHighDutyMinutes;

  /// True when showing cached Firestore data without an active server connection.
  bool get isOfflineMode => _isOfflineMode;

  /// True while waiting for the first snapshot after selecting a room.
  bool get isLoading => _isLoading;

  /// Human-readable error message for non-blocking UI feedback.
  String? get errorMessage => _errorMessage;

  /// Cancels any previous listener and subscribes to [roomId] only (NFR-SUS-04).
  void selectRoom(String roomId, {ColdRoom? room}) {
    if (roomId.isEmpty) {
      unawaited(_subscription?.cancel());
      _subscription = null;
      _activeRoomId = null;
      _activeRoom = null;
      _latestReading = null;
      _zoneStatus = ZoneStatus.normal;
      _resetDutyCycleTracking();
      _isLoading = false;
      _errorMessage = null;
      _safeNotify();
      return;
    }

    // Avoid tearing down a healthy WebSocket stream on redundant widget rebuilds.
    if (roomId == _activeRoomId &&
        _subscription != null &&
        _errorMessage == null) {
      if (room != null) {
        updateActiveRoomConfig(room);
      }
      return;
    }

    // Cancel old room stream first to prevent leaks and double Firestore reads.
    unawaited(_subscription?.cancel());
    _activeRoomId = roomId;
    _activeRoom = room;
    _latestReading = null;
    _zoneStatus = ZoneStatus.normal;
    _lastEvaluatedReadingId = null;
    _lastEvaluatedTimestamp = null;
    _resetDutyCycleTracking();
    _isLoading = true;
    _isOfflineMode = false;
    _errorMessage = null;
    _safeNotify();

    _subscription = _repo
        .watchLatestReading(roomId)
        .listen(_onReading, onError: _onStreamError);
  }

  /// Re-evaluates the latest reading when room limits change on UI-02 (FR-03).
  void updateActiveRoomConfig(ColdRoom room) {
    if (_activeRoomId != room.roomId) return;
    _activeRoom = room;
    final reading = _latestReading;
    if (reading != null) {
      _zoneStatus = evaluateZoneStatus(reading, room);
      _updateCompressorAnomaly(reading, room);
      unawaited(_notifyEvaluated(reading, room));
    }
    _safeNotify();
  }

  /// Updates offline banner visibility from Firestore snapshot metadata (NFR-04).
  void setOfflineMode(bool offline) {
    if (_isOfflineMode == offline) return;
    _isOfflineMode = offline;
    _safeNotify();
  }

  /// Classifies a single sensor value against its limits using BR-02 rules.
  ///
  /// Null values are skipped so missing readings render as "--" without false alarms.
  ZoneStatus evaluateMetricStatus(
    double? value, {
    double? min,
    required double max,
  }) {
    if (value == null) return ZoneStatus.normal;

    if (min != null) {
      if (value < min || value > max) return ZoneStatus.critical;
      final range = max - min;
      if (range > 0) {
        final margin = range * AppConstants.warningBandRatio;
        if (value <= min + margin || value >= max - margin) {
          return ZoneStatus.warning;
        }
      } else if (value == min || value == max) {
        return ZoneStatus.warning;
      }
      return ZoneStatus.normal;
    }

    // Gas limits (C2H4, NH3) only enforce an upper threshold.
    if (value > max) return ZoneStatus.critical;
    final margin = max * AppConstants.warningBandRatio;
    if (max > 0 && value >= max - margin) {
      return ZoneStatus.warning;
    }
    return ZoneStatus.normal;
  }

  /// Evaluates overall room stability across all 4 environmental sensors (BR-02).
  ZoneStatus evaluateZoneStatus(TelemetryReading reading, ColdRoom room) {
    final checks = <ZoneStatus>[
      evaluateMetricStatus(
        reading.temperatureCelsius,
        min: room.minTempCelsius,
        max: room.maxTempCelsius,
      ),
      evaluateMetricStatus(
        reading.humidityRh,
        min: room.minHumidityRh,
        max: room.maxHumidityRh,
      ),
      evaluateMetricStatus(reading.ethylenePpm, max: room.maxEthylenePpm),
      evaluateMetricStatus(reading.ammoniaPpm, max: room.maxAmmoniaPpm),
    ];

    var worst = ZoneStatus.normal;
    for (final status in checks) {
      if (status.index > worst.index) {
        worst = status;
      }
    }
    return worst;
  }

  /// Returns true when compressor duty cycle exceeds expected + 15% for >= 10 min
  /// (NFR-SUS-01 / SDG 7.3).
  bool isCompressorAnomaly(
    TelemetryReading reading,
    ColdRoom room,
    int sustainedMinutes,
  ) {
    final dutyCycle = reading.compressorDutyCyclePct;
    if (dutyCycle == null) return false;
    final limit =
        room.expectedDutyCyclePct + AppConstants.dutyCycleAnomalyExcessPct;
    return dutyCycle > limit &&
        sustainedMinutes >= AppConstants.dutyCycleAnomalyMinMinutes;
  }

  /// Generates and writes a preset simulated telemetry packet (FR-06).
  ///
  /// Supported [presetName] values: `'normal'`, `'warning'`, `'high_temp'`,
  /// `'high_ethylene'`, `'high_ammonia'`, `'compressor_anomaly'`, `'compound_breach'`.
  Future<bool> injectSimulatedScenario(
    String roomId,
    String presetName, {
    ColdRoom? room,
  }) async {
    final targetRoom =
        room ?? (_activeRoom?.roomId == roomId ? _activeRoom : null);
    final minTemp = targetRoom?.minTempCelsius ?? AppConstants.defaultMinTemp;
    final maxTemp = targetRoom?.maxTempCelsius ?? AppConstants.defaultMaxTemp;
    final minHum = targetRoom?.minHumidityRh ?? AppConstants.defaultMinHumidity;
    final maxHum = targetRoom?.maxHumidityRh ?? AppConstants.defaultMaxHumidity;
    final maxC2h4 =
        targetRoom?.maxEthylenePpm ?? AppConstants.defaultMaxEthylenePpm;
    final maxNh3 =
        targetRoom?.maxAmmoniaPpm ?? AppConstants.defaultMaxAmmoniaPpm;
    final baseDuty =
        targetRoom?.expectedDutyCyclePct ??
        AppConstants.defaultExpectedDutyCyclePct;

    final midTemp = (minTemp + maxTemp) / 2;
    final midHum = ((minHum + maxHum) / 2).clamp(0.0, 100.0).toDouble();
    final tempRange = math.max(1.0, maxTemp - minTemp);

    double temp = midTemp;
    double hum = midHum;
    double c2h4 = math.min(0.5, maxC2h4 * 0.2);
    double nh3 = math.min(0.2, maxNh3 * 0.1);
    double duty = baseDuty;

    switch (presetName) {
      case 'normal':
        break;
      case 'warning':
        temp = maxTemp - (tempRange * (AppConstants.warningBandRatio / 2));
        c2h4 = maxC2h4 * 0.92;
        break;
      case 'high_temp':
        temp = maxTemp + 3.0;
        break;
      case 'high_ethylene':
        c2h4 = maxC2h4 + 7.4;
        break;
      case 'high_ammonia':
        nh3 = maxNh3 + 4.0;
        break;
      case 'compressor_anomaly':
        duty = (baseDuty + AppConstants.dutyCycleAnomalyExcessPct + 5.0)
            .clamp(0.0, 100.0)
            .toDouble();
        break;
      case 'compound_breach':
        temp = maxTemp + 2.8;
        c2h4 = maxC2h4 + 7.4;
        duty = (baseDuty + AppConstants.dutyCycleAnomalyExcessPct + 4.0)
            .clamp(0.0, 100.0)
            .toDouble();
        break;
      default:
        throw ArgumentError.value(
          presetName,
          'presetName',
          'Unknown simulation preset',
        );
    }

    if (presetName == 'compressor_anomaly' || presetName == 'compound_breach') {
      _highDutyCycleStartedAt ??= _clock().subtract(
        const Duration(minutes: AppConstants.dutyCycleAnomalyMinMinutes),
      );
    }

    final simulated = TelemetryReading(
      readingId: '',
      roomId: roomId,
      temperatureCelsius: double.parse(temp.toStringAsFixed(1)),
      humidityRh: double.parse(hum.toStringAsFixed(1)),
      ethylenePpm: double.parse(c2h4.toStringAsFixed(1)),
      ammoniaPpm: double.parse(nh3.toStringAsFixed(1)),
      compressorDutyCyclePct: double.parse(duty.toStringAsFixed(1)),
      isSimulated: true,
      timestamp: _clock(),
    );

    try {
      _errorMessage = null;
      await _repo.writeSimulatedReading(simulated);
      return true;
    } catch (error) {
      debugPrint('Simulated telemetry write failed: $error');
      _errorMessage = 'Failed to inject simulated scenario.';
      _safeNotify();
      return false;
    }
  }

  void _onReading(TelemetryReading? reading) {
    _isLoading = false;
    _isOfflineMode = false;
    _errorMessage = null;
    _latestReading = reading;

    final room = _activeRoom;
    if (reading == null || room == null) {
      _zoneStatus = ZoneStatus.normal;
      _resetDutyCycleTracking();
      _safeNotify();
      return;
    }

    _zoneStatus = evaluateZoneStatus(reading, room);
    _updateCompressorAnomaly(reading, room);

    // Skip duplicate evaluation callbacks caused purely by metadata refreshes.
    final isNewReading =
        reading.readingId != _lastEvaluatedReadingId ||
        reading.timestamp != _lastEvaluatedTimestamp;
    if (isNewReading) {
      _lastEvaluatedReadingId = reading.readingId;
      _lastEvaluatedTimestamp = reading.timestamp;
      unawaited(_notifyEvaluated(reading, room));
    }

    _safeNotify();
  }

  void _onStreamError(Object error) {
    debugPrint('Telemetry stream error for $_activeRoomId: $error');
    _isLoading = false;
    _isOfflineMode = true;
    _errorMessage = 'Offline - Showing Last Known Reading';
    _safeNotify();
  }

  void _updateCompressorAnomaly(TelemetryReading reading, ColdRoom room) {
    final dutyCycle = reading.compressorDutyCyclePct;
    final limit =
        room.expectedDutyCyclePct + AppConstants.dutyCycleAnomalyExcessPct;

    if (dutyCycle != null && dutyCycle > limit) {
      _highDutyCycleStartedAt ??= reading.timestamp;
      _sustainedHighDutyMinutes = math.max(
        0,
        reading.timestamp.difference(_highDutyCycleStartedAt!).inMinutes,
      );
      _hasCompressorAnomaly = isCompressorAnomaly(
        reading,
        room,
        _sustainedHighDutyMinutes,
      );
    } else {
      _resetDutyCycleTracking();
    }
  }

  void _resetDutyCycleTracking() {
    _highDutyCycleStartedAt = null;
    _sustainedHighDutyMinutes = 0;
    _hasCompressorAnomaly = false;
  }

  Future<void> _notifyEvaluated(TelemetryReading reading, ColdRoom room) async {
    final callback = onReadingEvaluated;
    if (callback == null) return;
    try {
      await callback(reading, room);
    } catch (error) {
      debugPrint('Telemetry breach hook failed: $error');
    }
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_subscription?.cancel());
    super.dispose();
  }
}
