// Requirements: FR-04, FR-05, FR-06, NFR-04, NFR-SUS-01 | Test Cases: TC-07 to TC-12, SUS-T02
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:fresh_guard/models/cold_room.dart';
import 'package:fresh_guard/models/telemetry_reading.dart';
import 'package:fresh_guard/providers/telemetry_provider.dart';
import 'package:fresh_guard/repositories/telemetry_repository.dart';

class MockTelemetryRepository extends Mock implements ITelemetryRepository {}

void main() {
  late MockTelemetryRepository mockRepo;
  late StreamController<TelemetryReading?> roomAController;
  late StreamController<TelemetryReading?> roomBController;

  const roomA = ColdRoom(
    roomId: 'room_a',
    roomName: 'Chiller Room A',
    targetStorageType: 'Leafy Greens',
    minTempCelsius: 0.5,
    maxTempCelsius: 4.0,
    minHumidityRh: 85.0,
    maxHumidityRh: 95.0,
    maxEthylenePpm: 5.0,
    maxAmmoniaPpm: 2.0,
    expectedDutyCyclePct: 65.0,
  );

  const roomB = ColdRoom(
    roomId: 'room_b',
    roomName: 'Chiller Room B',
    targetStorageType: 'Apples',
    minTempCelsius: 0.5,
    maxTempCelsius: 4.0,
    minHumidityRh: 85.0,
    maxHumidityRh: 95.0,
    maxEthylenePpm: 5.0,
    maxAmmoniaPpm: 2.0,
    expectedDutyCyclePct: 60.0,
  );

  setUpAll(() {
    registerFallbackValue(
      TelemetryReading(
        readingId: 'fallback',
        roomId: 'room_a',
        timestamp: DateTime(2026, 12, 15),
      ),
    );
  });

  setUp(() {
    mockRepo = MockTelemetryRepository();
    roomAController = StreamController<TelemetryReading?>.broadcast();
    roomBController = StreamController<TelemetryReading?>.broadcast();

    when(() => mockRepo.watchLatestReading('room_a'))
        .thenAnswer((_) => roomAController.stream);
    when(() => mockRepo.watchLatestReading('room_b'))
        .thenAnswer((_) => roomBController.stream);
    when(() => mockRepo.writeSimulatedReading(any())).thenAnswer((_) async {});
  });

  tearDown(() async {
    await roomAController.close();
    await roomBController.close();
  });

  group('Module 2: TelemetryProvider (TC-07 to TC-12, SUS-T02)', () {
    test(
      'TC-07: Live stream updates latestReading and notifies listeners',
      () async {
        final provider = TelemetryProvider(mockRepo);
        provider.selectRoom('room_a', room: roomA);

        final reading = TelemetryReading(
          readingId: 'tel_01',
          roomId: 'room_a',
          temperatureCelsius: 2.2,
          humidityRh: 90.0,
          ethylenePpm: 1.0,
          ammoniaPpm: 0.3,
          compressorDutyCyclePct: 65.0,
          timestamp: DateTime(2026, 12, 15, 10, 0),
        );

        roomAController.add(reading);
        await Future<void>.delayed(Duration.zero);

        expect(provider.latestReading?.temperatureCelsius, 2.2);
        expect(provider.latestReading?.humidityRh, 90.0);
        expect(provider.zoneStatus, ZoneStatus.normal);
        expect(provider.isLoading, isFalse);
        provider.dispose();
      },
    );

    test(
      'TC-08: Missing/null sensor field is handled safely without throwing',
      () async {
        final provider = TelemetryProvider(mockRepo);
        provider.selectRoom('room_a', room: roomA);

        final partialReading = TelemetryReading(
          readingId: 'tel_02',
          roomId: 'room_a',
          temperatureCelsius: 2.0,
          humidityRh: 90.0,
          ethylenePpm: 1.0,
          ammoniaPpm: null,
          timestamp: DateTime(2026, 12, 15, 10, 1),
        );

        roomAController.add(partialReading);
        await Future<void>.delayed(Duration.zero);

        expect(provider.latestReading?.ammoniaPpm, isNull);
        expect(
          provider.evaluateMetricStatus(null, max: roomA.maxAmmoniaPpm),
          ZoneStatus.normal,
        );
        expect(provider.zoneStatus, ZoneStatus.normal);
        provider.dispose();
      },
    );

    test('TC-09 & TC-10: BR-02 classifies Normal, Warning (within 10%) and Critical', () {
      final provider = TelemetryProvider(mockRepo);

      final normalReading = TelemetryReading(
        readingId: 'r1',
        roomId: 'room_a',
        temperatureCelsius: 2.2,
        humidityRh: 90.0,
        ethylenePpm: 1.0,
        ammoniaPpm: 0.4,
        timestamp: DateTime(2026, 12, 15, 10, 2),
      );
      expect(
        provider.evaluateZoneStatus(normalReading, roomA),
        ZoneStatus.normal,
      );

      // Within 10% of maxTemp (4.0 - 0.35 = 3.65) -> Warning
      final warningReading = TelemetryReading(
        readingId: 'r2',
        roomId: 'room_a',
        temperatureCelsius: 3.8,
        humidityRh: 90.0,
        ethylenePpm: 1.0,
        ammoniaPpm: 0.4,
        timestamp: DateTime(2026, 12, 15, 10, 3),
      );
      expect(
        provider.evaluateZoneStatus(warningReading, roomA),
        ZoneStatus.warning,
      );

      // Exceeds maxTemp (6.8 > 4.0) -> Critical
      final criticalReading = TelemetryReading(
        readingId: 'r3',
        roomId: 'room_a',
        temperatureCelsius: 6.8,
        humidityRh: 90.0,
        ethylenePpm: 1.0,
        ammoniaPpm: 0.4,
        timestamp: DateTime(2026, 12, 15, 10, 4),
      );
      expect(
        provider.evaluateZoneStatus(criticalReading, roomA),
        ZoneStatus.critical,
      );
      provider.dispose();
    });

    test('TC-11: Switching room cancels old listener and subscribes only to new room', () async {
      final provider = TelemetryProvider(mockRepo);
      provider.selectRoom('room_a', room: roomA);
      expect(provider.activeRoomId, 'room_a');

      provider.selectRoom('room_b', room: roomB);
      expect(provider.activeRoomId, 'room_b');

      verify(() => mockRepo.watchLatestReading('room_a')).called(1);
      verify(() => mockRepo.watchLatestReading('room_b')).called(1);
      provider.dispose();
    });

    test('TC-12: injectSimulatedScenario writes ethylene breach payload to repository', () async {
      final provider = TelemetryProvider(mockRepo);
      provider.selectRoom('room_a', room: roomA);

      final ok = await provider.injectSimulatedScenario(
        'room_a',
        'high_ethylene',
        room: roomA,
      );

      expect(ok, isTrue);
      final captured =
          verify(() => mockRepo.writeSimulatedReading(captureAny()))
                  .captured
                  .single
              as TelemetryReading;
      expect(captured.roomId, 'room_a');
      expect(captured.isSimulated, isTrue);
      expect(captured.ethylenePpm, greaterThan(roomA.maxEthylenePpm));
      provider.dispose();
    });

    test('SUS-T02 (NFR-SUS-01 [SDG 7.3]): Flags compressor anomaly when >15% above baseline for >=10m', () async {
      final provider = TelemetryProvider(mockRepo);
      provider.selectRoom('room_a', room: roomA);

      final t0 = DateTime(2026, 12, 15, 10, 0);
      final t10 = DateTime(2026, 12, 15, 10, 10);

      // 84% > 65% + 15% (80%) at t=0 -> not yet 10 minutes
      roomAController.add(
        TelemetryReading(
          readingId: 'c1',
          roomId: 'room_a',
          temperatureCelsius: 2.5,
          humidityRh: 90.0,
          ethylenePpm: 1.0,
          ammoniaPpm: 0.4,
          compressorDutyCyclePct: 84.0,
          timestamp: t0,
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(provider.hasCompressorAnomaly, isFalse);

      // Still 84% at t=10m -> anomaly flagged
      roomAController.add(
        TelemetryReading(
          readingId: 'c2',
          roomId: 'room_a',
          temperatureCelsius: 2.5,
          humidityRh: 90.0,
          ethylenePpm: 1.0,
          ammoniaPpm: 0.4,
          compressorDutyCyclePct: 84.0,
          timestamp: t10,
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(provider.hasCompressorAnomaly, isTrue);
      expect(provider.sustainedHighDutyMinutes, greaterThanOrEqualTo(10));
      provider.dispose();
    });

    test(
      'NFR-04: Stream error enables non-blocking Offline Mode without crashing',
      () async {
        final provider = TelemetryProvider(mockRepo);
        provider.selectRoom('room_a', room: roomA);

        roomAController.addError(Exception('Network dropped'));
        await Future<void>.delayed(Duration.zero);

        expect(provider.isOfflineMode, isTrue);
        expect(provider.errorMessage, contains('Offline'));
        provider.dispose();
      },
    );
  });
}
