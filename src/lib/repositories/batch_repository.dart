// Requirements: FR-10, FR-11, FR-12, FR-SUS-01 | NFR-06 (mockable interface)
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/inventory_batch.dart';

/// Abstract repository interface isolating batch persistence from business
/// logic so [FefoProvider] can be unit-tested with `mocktail` without live Firebase.
abstract class IBatchRepository {
  /// Streams all batches with `dispatchStatus == "Active"`.
  Stream<List<InventoryBatch>> watchActiveBatches();

  /// Streams dispatched batches retained within the 90-day history window.
  Stream<List<InventoryBatch>> watchDispatchedHistory();

  /// Persists a newly registered [batch] document to `batches/{batchId}`.
  Future<void> addBatch(InventoryBatch batch);

  /// Updates an existing [batch] document (e.g. after BR-03 stress penalty).
  Future<void> updateBatch(InventoryBatch batch);

  /// Marks the specified batch as dispatched and records FR-SUS-01 outcome.
  Future<void> markDispatched({
    required String batchId,
    required String dispatchedBy,
    required DateTime dispatchedAt,
    required bool savedFromBreach,
  });
}