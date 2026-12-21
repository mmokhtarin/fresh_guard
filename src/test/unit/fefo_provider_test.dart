// Requirements: FR-10, FR-11, FR-12, FR-SUS-01 | Business Rules: BR-01, BR-03, BR-04
// Unit tests for FefoProvider using mocktail (no live Firebase).

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:fresh_guard/models/inventory_batch.dart';
import 'package:fresh_guard/providers/fefo_provider.dart';
import 'package:fresh_guard/repositories/batch_repository.dart';

class MockBatchRepository extends Mock implements IBatchRepository {}

class FakeInventoryBatch extends Fake implements InventoryBatch {}

InventoryBatch _makeBatch({
  required String id,
  required String code,
  required String produce,
  required int crates,
  required String roomId,
  required DateTime expiry,
  int stressPenaltyHours = 0,
  bool isStressed = false,
  bool savedFromBreach = false,
  String dispatchStatus = 'Active',
}) {
  return InventoryBatch(
    batchId: id,
    batchCode: code,
    produceName: produce,
    quantityCrates: crates,
    roomId: roomId,
    arrivalDate: DateTime.now().subtract(const Duration(days: 1)),
    initialExpiryDate: expiry,
    effectiveExpiryDate: expiry,
    stressPenaltyHours: stressPenaltyHours,
    isStressed: isStressed,
    savedFromBreach: savedFromBreach,
    dispatchStatus: dispatchStatus,
  );
}

void main() {
  late MockBatchRepository mockRepo;
  late StreamController<List<InventoryBatch>> activeController;
  late StreamController<List<InventoryBatch>> historyController;
  late String currentRole;
  late FefoProvider provider;

  setUpAll(() {
    registerFallbackValue(FakeInventoryBatch());
  });

  setUp(() {
    mockRepo = MockBatchRepository();
    activeController = StreamController<List<InventoryBatch>>.broadcast();
    historyController = StreamController<List<InventoryBatch>>.broadcast();
    currentRole = 'manager';

    when(() => mockRepo.watchActiveBatches())
        .thenAnswer((_) => activeController.stream);
    when(() => mockRepo.watchDispatchedHistory())
        .thenAnswer((_) => historyController.stream);
    when(() => mockRepo.addBatch(any())).thenAnswer((_) async {});
    when(() => mockRepo.updateBatch(any())).thenAnswer((_) async {});
    when(
      () => mockRepo.markDispatched(
        batchId: any(named: 'batchId'),
        dispatchedBy: any(named: 'dispatchedBy'),
        dispatchedAt: any(named: 'dispatchedAt'),
        savedFromBreach: any(named: 'savedFromBreach'),
      ),
    ).thenAnswer((_) async {});

    provider = FefoProvider(
      repo: mockRepo,
      getCurrentUserId: () => 'staff-001',
      getCurrentUserRole: () => currentRole,
    );
    provider.startListening();
  });

  tearDown(() async {
    provider.dispose();
    await activeController.close();
    await historyController.close();
  });

  test('TC-19: register valid batch stores stressPenaltyHours = 0', () async {
    final expiry = DateTime.now().add(const Duration(days: 5));
    final batch = _makeBatch(
      id: 'b-104',
      code: '#B-104',
      produce: 'Spinach',
      crates: 20,
      roomId: 'room-a',
      expiry: expiry,
    );

    await provider.registerBatch(batch);

    final saved = provider.sortedActiveQueue.single;
    expect(saved.batchCode, '#B-104');
    expect(saved.produceName, 'Spinach');
    expect(saved.quantityCrates, 20);
    expect(saved.roomId, 'room-a');
    expect(saved.stressPenaltyHours, 0);
    expect(saved.isStressed, isFalse);
    expect(saved.dispatchStatus, 'Active');
    verify(() => mockRepo.addBatch(any())).called(1);
  });

  test(
    'TC-20: expiry yesterday is rejected with ValidationException',
    () async {
      final yesterday = DateTime.now().subtract(const Duration(days: 1));
      final batch = _makeBatch(
        id: 'b-bad',
        code: '#B-999',
        produce: 'Kale',
        crates: 10,
        roomId: 'room-a',
        expiry: yesterday,
      );

      await expectLater(
        () => provider.registerBatch(batch),
        throwsA(
          isA<ValidationException>().having(
            (e) => e.message,
            'message',
            'Expiration date must be in the future.',
          ),
        ),
      );
      verifyNever(() => mockRepo.addBatch(any()));
    },
  );

  test('TC-21: 15-min breach in Room A reduces 48h batch to 42h and flags stressed', () async {
    final initialExpiry = DateTime.now().add(const Duration(hours: 48));
    activeController.add([
      _makeBatch(
        id: 'b-104',
        code: '#B-104',
        produce: 'Spinach',
        crates: 20,
        roomId: 'room-a',
        expiry: initialExpiry,
      ),
    ]);
    await Future<void>.delayed(Duration.zero);

    await provider.applyStressPenalty('room-a', 15);

    final updated = provider.sortedActiveQueue.single;
    expect(updated.stressPenaltyHours, 6);
    expect(updated.isStressed, isTrue);
    expect(
      updated.effectiveExpiryDate,
      initialExpiry.subtract(const Duration(hours: 6)),
    );
  });

  test('TC-22: batch in Room B is unchanged when Room A breaches', () async {
    final expiryB = DateTime.now().add(const Duration(hours: 48));
    activeController.add([
      _makeBatch(
        id: 'b-108',
        code: '#B-108',
        produce: 'Apples',
        crates: 15,
        roomId: 'room-b',
        expiry: expiryB,
      ),
    ]);
    await Future<void>.delayed(Duration.zero);

    await provider.applyStressPenalty('room-a', 30);

    final unchanged = provider.sortedActiveQueue.single;
    expect(unchanged.stressPenaltyHours, 0);
    expect(unchanged.isStressed, isFalse);
    expect(unchanged.effectiveExpiryDate, expiryB);
    verifyNever(() => mockRepo.updateBatch(any()));
  });

  test(
    'TC-23: B-104 (50h reduced to 38h) ranks #1 ahead of B-101 (48h)',
    () async {
      final now = DateTime.now();
      final b101 = _makeBatch(
        id: 'b-101',
        code: '#B-101',
        produce: 'Lettuce',
        crates: 12,
        roomId: 'room-b',
        expiry: now.add(const Duration(hours: 48)),
      );
      final b104 = _makeBatch(
        id: 'b-104',
        code: '#B-104',
        produce: 'Spinach',
        crates: 20,
        roomId: 'room-a',
        expiry: now.add(const Duration(hours: 50)),
      );
      activeController.add([b101, b104]);
      await Future<void>.delayed(Duration.zero);

      // 30 min = 2 blocks = -12 h (50 h -> 38 h)
      await provider.applyStressPenalty('room-a', 30);

      final queue = provider.sortedActiveQueue;
      expect(queue[0].batchCode, '#B-104');
      expect(queue[1].batchCode, '#B-101');
    },
  );

  test('TC-24: dispatching rank #1 promotes B-101 to #1', () async {
    final now = DateTime.now();
    activeController.add([
      _makeBatch(
        id: 'b-104',
        code: '#B-104',
        produce: 'Spinach',
        crates: 20,
        roomId: 'room-a',
        expiry: now.add(const Duration(hours: 12)),
      ),
      _makeBatch(
        id: 'b-101',
        code: '#B-101',
        produce: 'Lettuce',
        crates: 12,
        roomId: 'room-b',
        expiry: now.add(const Duration(hours: 48)),
      ),
    ]);
    await Future<void>.delayed(Duration.zero);

    await provider.dispatchBatch('b-104', 'staff-001');

    expect(provider.sortedActiveQueue.single.batchCode, '#B-101');
    expect(provider.dispatchedHistory.single.dispatchStatus, 'Dispatched');
  });

  test('BR-03 boundaries: 14m=0, 15m=1, 45m=3 blocks, idempotent delta and CRITICAL flag', () async {
    final expiry = DateTime.now().add(const Duration(hours: 10));
    activeController.add([
      _makeBatch(
        id: 'b-104',
        code: '#B-104',
        produce: 'Spinach',
        crates: 20,
        roomId: 'room-a',
        expiry: expiry,
      ),
    ]);
    await Future<void>.delayed(Duration.zero);

    await provider.applyStressPenalty('room-a', 14);
    expect(provider.sortedActiveQueue.single.stressPenaltyHours, 0);

    await provider.applyStressPenalty('room-a', 15);
    expect(provider.sortedActiveQueue.single.stressPenaltyHours, 6);

    // Calling again with same duration applies 0 delta (idempotent)
    await provider.applyStressPenalty('room-a', 15);
    expect(provider.sortedActiveQueue.single.stressPenaltyHours, 6);

    // Updating to 45 min applies only delta (3 - 1 = 2 blocks = -12 h, total -18 h)
    await provider.applyStressPenalty('room-a', 45);
    final criticalBatch = provider.sortedActiveQueue.single;
    expect(criticalBatch.stressPenaltyHours, 18);
    expect(provider.isCriticalExpired(criticalBatch), isTrue);
  });

  test('SUS-T01: dispatching stressed batch before expiry adds to totalCratesSaved', () async {
    final now = DateTime.now();
    activeController.add([
      _makeBatch(
        id: 'b-stressed',
        code: '#B-104',
        produce: 'Spinach',
        crates: 20,
        roomId: 'room-a',
        expiry: now.add(const Duration(hours: 20)),
        stressPenaltyHours: 6,
        isStressed: true,
      ),
      _makeBatch(
        id: 'b-normal',
        code: '#B-109',
        produce: 'Apples',
        crates: 30,
        roomId: 'room-b',
        expiry: now.add(const Duration(hours: 96)),
        isStressed: false,
      ),
    ]);
    await Future<void>.delayed(Duration.zero);

    await provider.dispatchBatch('b-stressed', 'staff-001');
    await provider.dispatchBatch('b-normal', 'staff-001');

    final stressedRecord = provider.dispatchedHistory.firstWhere(
      (b) => b.batchId == 'b-stressed',
    );
    final normalRecord = provider.dispatchedHistory.firstWhere(
      (b) => b.batchId == 'b-normal',
    );

    expect(stressedRecord.savedFromBreach, isTrue);
    expect(normalRecord.savedFromBreach, isFalse);
    expect(provider.totalCratesSaved, 20);
  });

  test('BR-01 RBAC: auditor cannot register or dispatch batches', () async {
    currentRole = 'auditor';
    final expiry = DateTime.now().add(const Duration(days: 5));
    final batch = _makeBatch(
      id: 'b-104',
      code: '#B-104',
      produce: 'Spinach',
      crates: 20,
      roomId: 'room-a',
      expiry: expiry,
    );

    await expectLater(
      () => provider.registerBatch(batch),
      throwsA(isA<PermissionException>()),
    );
    await expectLater(
      () => provider.dispatchBatch('b-104', 'auditor-001'),
      throwsA(isA<PermissionException>()),
    );
  });
}
