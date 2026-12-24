// Requirements: FR-04, FR-05, FR-07, FR-11, FR-12, FR-AI-01, FR-SUS-01 | BR-02, BR-03, BR-04
// End-to-End Integration Test: Breach -> AI Diagnosis -> FEFO Stress Penalty -> Dispatch
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:fresh_guard/models/cold_room.dart';
import 'package:fresh_guard/models/diagnostic_report.dart';
import 'package:fresh_guard/models/inventory_batch.dart';
import 'package:fresh_guard/models/telemetry_reading.dart';
import 'package:fresh_guard/providers/diagnostic_provider.dart';
import 'package:fresh_guard/providers/fefo_provider.dart';
import 'package:fresh_guard/providers/telemetry_provider.dart';
import 'package:fresh_guard/repositories/batch_repository.dart';
import 'package:fresh_guard/repositories/telemetry_repository.dart';
import 'package:fresh_guard/services/diagnostic_service.dart';

class MockTelemetryRepository extends Mock implements ITelemetryRepository {}

class MockDiagnosticService extends Mock implements IDiagnosticService {}

class MockBatchRepository extends Mock implements IBatchRepository {}

void main() {
  late MockTelemetryRepository mockTelemetryRepo;
  late MockDiagnosticService mockDiagnosticService;
  late MockBatchRepository mockBatchRepo;
  late StreamController<TelemetryReading?> telemetryController;
  late StreamController<List<InventoryBatch>> activeBatchesController;
  late StreamController<List<InventoryBatch>> historyBatchesController;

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

  setUpAll(() {
    registerFallbackValue(
      TelemetryReading(
        readingId: 'fb',
        roomId: 'room_a',
        timestamp: DateTime(2026, 12, 15),
      ),
    );
    registerFallbackValue(roomA);
    registerFallbackValue(
      InventoryBatch(
        batchId: 'fb',
        batchCode: '#B-000',
        produceName: 'Test',
        quantityCrates: 1,
        roomId: 'room_a',
        arrivalDate: DateTime(2026, 12, 15),
        initialExpiryDate: DateTime(2026, 12, 20),
        effectiveExpiryDate: DateTime(2026, 12, 20),
      ),
    );
  });

  setUp(() {
    mockTelemetryRepo = MockTelemetryRepository();
    mockDiagnosticService = MockDiagnosticService();
    mockBatchRepo = MockBatchRepository();

    telemetryController = StreamController<TelemetryReading?>.broadcast();
    activeBatchesController =
        StreamController<List<InventoryBatch>>.broadcast();
    historyBatchesController =
        StreamController<List<InventoryBatch>>.broadcast();

    when(() => mockTelemetryRepo.watchLatestReading('room_a'))
        .thenAnswer((_) => telemetryController.stream);
    when(() => mockBatchRepo.watchActiveBatches())
        .thenAnswer((_) => activeBatchesController.stream);
    when(() => mockBatchRepo.watchDispatchedHistory())
        .thenAnswer((_) => historyBatchesController.stream);
    when(() => mockBatchRepo.updateBatch(any())).thenAnswer((_) async {});
    when(
      () => mockBatchRepo.markDispatched(
        batchId: any(named: 'batchId'),
        dispatchedBy: any(named: 'dispatchedBy'),
        dispatchedAt: any(named: 'dispatchedAt'),
        savedFromBreach: any(named: 'savedFromBreach'),
      ),
    ).thenAnswer((_) async {});
  });

  tearDown(() async {
    await telemetryController.close();
    await activeBatchesController.close();
    await historyBatchesController.close();
  });

  test('End-to-End Flow: Critical Breach -> AI Diagnosis -> BR-03 Penalty -> FEFO Dispatch (SDG 12.3)', () async {
    final now = DateTime.now();
    final batchA = InventoryBatch(
      batchId: 'bat_104',
      batchCode: '#B-104',
      produceName: 'Spinach',
      quantityCrates: 42,
      roomId: 'room_a',
      arrivalDate: now.subtract(const Duration(hours: 6)),
      initialExpiryDate: now.add(const Duration(hours: 48)),
      effectiveExpiryDate: now.add(const Duration(hours: 48)),
    );
    final batchB = InventoryBatch(
      batchId: 'bat_101',
      batchCode: '#B-101',
      produceName: 'Apples',
      quantityCrates: 30,
      roomId: 'room_b',
      arrivalDate: now.subtract(const Duration(hours: 4)),
      initialExpiryDate: now.add(const Duration(hours: 45)),
      effectiveExpiryDate: now.add(const Duration(hours: 45)),
    );

    final telemetryProvider = TelemetryProvider(mockTelemetryRepo);
    final diagnosticProvider = DiagnosticProvider(
      diagnosticService: mockDiagnosticService,
    );
    final fefoProvider = FefoProvider(
      repo: mockBatchRepo,
      getCurrentUserId: () => 'op-001',
      getCurrentUserRole: () => 'operator',
    )..startListening();

    // Seed active batches: #B-101 (45h) initially ranks above #B-104 (48h)
    activeBatchesController.add([batchA, batchB]);
    historyBatchesController.add([]);
    await Future<void>.delayed(Duration.zero);
    expect(fefoProvider.sortedActiveQueue.first.batchCode, '#B-101');

    // Step 1: Critical breach arrives on Room A (FR-04, FR-05, FR-07)
    bool breachHookFired = false;
    telemetryProvider.onReadingEvaluated = (reading, room) {
      breachHookFired = true;
    };
    telemetryProvider.selectRoom('room_a', room: roomA);

    final breachReading = TelemetryReading(
      readingId: 'tel_breach',
      roomId: 'room_a',
      temperatureCelsius: 6.8,
      humidityRh: 88.0,
      ethylenePpm: 12.4,
      ammoniaPpm: 0.8,
      compressorDutyCyclePct: 84.0,
      timestamp: now,
    );
    telemetryController.add(breachReading);
    await Future<void>.delayed(Duration.zero);

    expect(telemetryProvider.zoneStatus, ZoneStatus.critical);
    expect(breachHookFired, isTrue);

    // Step 2: Operator runs AI Diagnosis (FR-AI-01)
    when(() => mockDiagnosticService.requestDiagnosis(any(), any(), any()))
        .thenAnswer(
          (_) async => const DiagnosticReport(
            rootCause: 'Compressor stall with accelerated ethylene ripening.',
            spoilageRiskLevel: 'Critical',
            correctiveSteps: [
              'Engage backup chiller line.',
              'Run catalytic ethylene scrubber.',
              'Expedite stressed crates to front.',
            ],
            fefoRecommendation: 'Dispatch #B-104 Spinach immediately.',
          ),
        );

    await diagnosticProvider.runDiagnosis(breachReading, roomA, 15);
    expect(diagnosticProvider.currentReport, isNotNull);
    expect(diagnosticProvider.currentReport!.spoilageRiskLevel, 'Critical');

    // Step 3: BR-03 stress penalty (-6h for 15m breach) updates #B-104 from 48h -> 42h
    await fefoProvider.applyStressPenalty('room_a', 15);
    final updatedBatchA =
        verify(() => mockBatchRepo.updateBatch(captureAny())).captured.single
            as InventoryBatch;
    expect(updatedBatchA.batchId, 'bat_104');
    expect(updatedBatchA.isStressed, isTrue);
    expect(updatedBatchA.stressPenaltyHours, 6);

    // Emit updated queue -> #B-104 (42h) overtakes #B-101 (45h) as Priority #1
    activeBatchesController.add([updatedBatchA, batchB]);
    await Future<void>.delayed(Duration.zero);
    expect(fefoProvider.sortedActiveQueue.first.batchCode, '#B-104');

    // Step 4: Dispatch stressed #B-104 before expiry -> savedFromBreach = true (FR-SUS-01)
    await fefoProvider.dispatchBatch('bat_104', 'op-001');
    verify(
      () => mockBatchRepo.markDispatched(
        batchId: 'bat_104',
        dispatchedBy: 'op-001',
        dispatchedAt: any(named: 'dispatchedAt'),
        savedFromBreach: true,
      ),
    ).called(1);

    telemetryProvider.dispose();
    diagnosticProvider.dispose();
    fefoProvider.dispose();
  });
}
