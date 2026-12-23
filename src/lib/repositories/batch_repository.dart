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

/// Cloud Firestore implementation of [IBatchRepository] targeting the
/// `batches/{batchId}` collection.
class FirestoreBatchRepository implements IBatchRepository {
  static const String _collectionName = 'batches';
  static const int _historyRetentionDays = 90;

  final FirebaseFirestore _firestore;

  /// Creates a [FirestoreBatchRepository], defaulting to [FirebaseFirestore.instance].
  FirestoreBatchRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _batchesRef =>
      _firestore.collection(_collectionName);

  @override
  Stream<List<InventoryBatch>> watchActiveBatches() {
    // BR-04 sorting is performed client-side in FefoProvider to avoid extra
    // Firestore composite indexes and keep offline sorting instant (< 5 ms).
    return _batchesRef
        .where('dispatchStatus', isEqualTo: 'Active')
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => InventoryBatch.fromJson(doc.data(), doc.id))
              .toList(),
        );
  }
    @override
  Stream<List<InventoryBatch>> watchDispatchedHistory() {
    // SRS Table 3.10: Filter 90-day retention client-side to avoid Firestore composite indexes.
    final cutoff = DateTime.now().subtract(
      const Duration(days: _historyRetentionDays),
    );
    return _batchesRef
        .where('dispatchStatus', isEqualTo: 'Dispatched')
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => InventoryBatch.fromJson(doc.data(), doc.id))
              .where(
                (batch) =>
                    batch.dispatchedAt == null ||
                    !batch.dispatchedAt!.isBefore(cutoff),
              )
              .toList(),
        );
  }
  @override
  Future<void> addBatch(InventoryBatch batch) async {
    await _batchesRef.doc(batch.batchId).set(batch.toJson());
  }

  @override
  Future<void> updateBatch(InventoryBatch batch) async {
    await _batchesRef.doc(batch.batchId).update(batch.toJson());
  }

  @override
  Future<void> markDispatched({
    required String batchId,
    required String dispatchedBy,
    required DateTime dispatchedAt,
    required bool savedFromBreach,
  }) async {
    await _batchesRef.doc(batchId).update({
      'dispatchStatus': 'Dispatched',
      'dispatchedBy': dispatchedBy,
      'dispatchedAt': Timestamp.fromDate(dispatchedAt),
      'savedFromBreach': savedFromBreach,
    });
  }
}
