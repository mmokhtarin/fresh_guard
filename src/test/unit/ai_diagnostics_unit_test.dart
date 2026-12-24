import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:fresh_guard/models/cold_room.dart';
import 'package:fresh_guard/models/telemetry_reading.dart';
import 'package:fresh_guard/services/diagnostic_service.dart';
import 'package:fresh_guard/services/local_heuristic_engine.dart';
import 'package:http/http.dart' as http;
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MockHttpClient extends Mock implements http.Client {}

void main() {
  late ColdRoom testRoom;
  late TelemetryReading ethyleneBreachReading;
  late TelemetryReading ammoniaBreachReading;
  late TelemetryReading tempBreachReading;
  late TelemetryReading nominalReading;

  setUpAll(() {
    registerFallbackValue(Uri.parse('https://example.com'));
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});

    testRoom = const ColdRoom(
      roomId: 'room-01',
      roomName: 'Chiller A',
      targetStorageType: 'Leafy Greens',
      minTempCelsius: 0.0,
      maxTempCelsius: 4.0,
      minHumidityRh: 85.0,
      maxHumidityRh: 95.0,
      maxEthylenePpm: 5.0,
      maxAmmoniaPpm: 2.0,
      expectedDutyCyclePct: 65.0,
      currentStatus: 'Critical',
    );

    ethyleneBreachReading = TelemetryReading(
      readingId: 'r1',
      roomId: 'room-01',
      temperatureCelsius: 2.5,
      humidityRh: 90.0,
      ethylenePpm: 8.5,
      ammoniaPpm: 0.5,
      compressorDutyCyclePct: 60.0,
      timestamp: DateTime(2026, 12, 23),
    );

    ammoniaBreachReading = TelemetryReading(
      readingId: 'r2',
      roomId: 'room-01',
      temperatureCelsius: 2.0,
      humidityRh: 88.0,
      ethylenePpm: 1.0,
      ammoniaPpm: 4.2,
      compressorDutyCyclePct: 62.0,
      timestamp: DateTime(2026, 12, 23),
    );

    tempBreachReading = TelemetryReading(
      readingId: 'r3',
      roomId: 'room-01',
      temperatureCelsius: 8.5,
      humidityRh: 88.0,
      ethylenePpm: 1.0,
      ammoniaPpm: 0.2,
      compressorDutyCyclePct: 92.0,
      timestamp: DateTime(2026, 12, 23),
    );

    nominalReading = TelemetryReading(
      readingId: 'r4',
      roomId: 'room-01',
      temperatureCelsius: 2.0,
      humidityRh: 90.0,
      ethylenePpm: 1.0,
      ammoniaPpm: 0.2,
      compressorDutyCyclePct: 55.0,
      timestamp: DateTime(2026, 12, 23),
    );
  });

  group('LocalHeuristicEngine (FR-AI-03 / TC-25 to TC-28)', () {
    const engine = LocalHeuristicEngine();

    test('TC-25: Detects ammonia breach as Critical priority', () {
      final report = engine.evaluateOffline(ammoniaBreachReading, testRoom);
      expect(report.isFromFallback, isTrue);
      expect(report.spoilageRiskLevel, 'Critical');
      expect(report.rootCause.toLowerCase(), contains('ammonia'));
      expect(report.correctiveSteps.length, 3);
    });

    test('TC-26: Detects ethylene breach as Critical with FEFO promotion', () {
      final report = engine.evaluateOffline(ethyleneBreachReading, testRoom);
      expect(report.isFromFallback, isTrue);
      expect(report.spoilageRiskLevel, 'Critical');
      expect(report.rootCause.toLowerCase(), contains('ethylene'));
      expect(report.fefoRecommendation, contains('Priority #1'));
    });

    test(
      'TC-27: Detects temperature excursion and notes elevated compressor duty',
      () {
        final report = engine.evaluateOffline(tempBreachReading, testRoom);
        expect(report.isFromFallback, isTrue);
        expect(report.spoilageRiskLevel, 'Critical');
        expect(report.rootCause, contains('Compressor duty cycle'));
      },
    );

    test('TC-28: Executes offline heuristic fallback in under 200ms', () {
      final stopwatch = Stopwatch()..start();
      final report = engine.evaluateOffline(nominalReading, testRoom);
      stopwatch.stop();

      expect(stopwatch.elapsedMilliseconds, lessThan(200));
      expect(report.spoilageRiskLevel, 'Low');
      expect(report.isFromFallback, isTrue);
    });
  });

  group('DiagnosticService (FR-AI-01, FR-AI-02, FR-AI-03, NFR-AI-04 / TC-29 to TC-32)', () {
    late MockHttpClient mockHttpClient;
    late DiagnosticService service;

    final validAiResponse = jsonEncode({
      'rootCause': 'Evaporator frost build-up restricting airflow.',
      'spoilageRiskLevel': 'Moderate',
      'correctiveSteps': [
        'Initiate manual defrost cycle.',
        'Check door seal alignment.',
        'Monitor return air temp for 15 minutes.',
      ],
      'fefoRecommendation': 'Move Batch #104 to top of dispatch queue.',
    });

    setUp(() {
      mockHttpClient = MockHttpClient();
      service = DiagnosticService(client: mockHttpClient);
    });

    test(
      'TC-29: Returns parsed Gemini report on HTTP 200 and strips PII',
      () async {
        when(
          () => mockHttpClient.post(
            any(),
            headers: any(named: 'headers'),
            body: any(named: 'body'),
          ),
        ).thenAnswer((_) async => http.Response(validAiResponse, 200));

        final report = await service.requestDiagnosis(
          tempBreachReading,
          testRoom,
          15,
        );

        expect(report.isFromFallback, isFalse);
        expect(report.isCached, isFalse);
        expect(report.spoilageRiskLevel, 'Moderate');
        expect(report.correctiveSteps.length, 3);

        final captured =
            verify(
                  () => mockHttpClient.post(
                    any(),
                    headers: any(named: 'headers'),
                    body: captureAny(named: 'body'),
                  ),
                ).captured.single
                as String;

        final sentBody = jsonDecode(captured) as Map<String, dynamic>;
        expect(sentBody.containsKey('roomName'), isFalse);
        expect(sentBody.containsKey('updatedBy'), isFalse);
        expect(sentBody['target_storage_type'], 'Leafy Greens');
      },
    );

    test('TC-30: Serves identical reading from 5-minute local cache', () async {
      when(
        () => mockHttpClient.post(
          any(),
          headers: any(named: 'headers'),
          body: any(named: 'body'),
        ),
      ).thenAnswer((_) async => http.Response(validAiResponse, 200));

      await service.requestDiagnosis(tempBreachReading, testRoom, 15);
      final cachedReport = await service.requestDiagnosis(
        tempBreachReading,
        testRoom,
        15,
      );

      expect(cachedReport.isCached, isTrue);
      expect(cachedReport.isFromFallback, isFalse);
      verify(
        () => mockHttpClient.post(
          any(),
          headers: any(named: 'headers'),
          body: any(named: 'body'),
        ),
      ).called(1);
    });

    test(
      'TC-31: Enforces 5 requests / 10 min rate limit and falls back locally',
      () async {
        final now = DateTime.now().millisecondsSinceEpoch.toString();
        SharedPreferences.setMockInitialValues({
          'ai_request_log_room-01': [now, now, now, now, now],
        });

        final report = await service.requestDiagnosis(
          ethyleneBreachReading,
          testRoom,
          10,
        );

        expect(report.isFromFallback, isTrue);
        verifyNever(
          () => mockHttpClient.post(
            any(),
            headers: any(named: 'headers'),
            body: any(named: 'body'),
          ),
        );
      },
    );

    test(
      'TC-32: Cuts over to local fallback on HTTP 500 or network exception',
      () async {
        when(
          () => mockHttpClient.post(
            any(),
            headers: any(named: 'headers'),
            body: any(named: 'body'),
          ),
        ).thenThrow(Exception('No internet connection'));

        final report = await service.requestDiagnosis(
          ammoniaBreachReading,
          testRoom,
          20,
        );

        expect(report.isFromFallback, isTrue);
        expect(report.spoilageRiskLevel, 'Critical');
      },
    );
  });
}
