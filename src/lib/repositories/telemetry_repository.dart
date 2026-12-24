// Requirements: FR-04, FR-06, NFR-01, NFR-04, NFR-SUS-04
import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/telemetry_reading.dart';

/// Abstract contract for live room telemetry and simulated writes (FR-04, FR-06).
abstract class ITelemetryRepository {
  /// Streams only the latest reading for [roomId] to keep mobile data <= 2 MB / 10 min (NFR-SUS-04).
  Stream<TelemetryReading?> watchLatestReading(String roomId);

  /// Persists a test scenario reading with `isSimulated = true` (FR-06).
  Future<void> writeSimulatedReading(TelemetryReading reading);
}

/// Cloud Firestore implementation of [ITelemetryRepository].
class FirestoreTelemetryRepository implements ITelemetryRepository {
  final FirebaseFirestore _firestore;

  /// Optional callback invoked when Firestore cache/network state changes.
  void Function(bool isFromCache)? onCacheStateChanged;
  bool _isLastSnapshotFromCache = false;

  FirestoreTelemetryRepository({
    FirebaseFirestore? firestore,
    this.onCacheStateChanged,
  }) : _firestore = firestore ?? FirebaseFirestore.instance;

  /// True when the latest telemetry snapshot came from local disk cache.
  bool get isLastSnapshotFromCache => _isLastSnapshotFromCache;

  @override
  Stream<TelemetryReading?> watchLatestReading(String roomId) {
    // NFR-SUS-04: Scoped to one roomId; pick latest reading client-side to avoid Firestore composite indexes.
    return _firestore
        .collection('telemetry')
        .where('roomId', isEqualTo: roomId)
        .snapshots(includeMetadataChanges: true)
        .map((snapshot) {
          final isFromCache = snapshot.metadata.isFromCache;
          if (isFromCache != _isLastSnapshotFromCache) {
            _isLastSnapshotFromCache = isFromCache;
            onCacheStateChanged?.call(isFromCache);
          }

          if (snapshot.docs.isEmpty) {
            return null;
          }

          final readings =
              snapshot.docs
                  .map((doc) => TelemetryReading.fromJson(doc.data(), doc.id))
                  .toList()
                ..sort((a, b) => b.timestamp.compareTo(a.timestamp));

          return readings.first;
        });
  }

  @override
  Future<void> writeSimulatedReading(TelemetryReading reading) async {
    final docRef = reading.readingId.isEmpty
        ? _firestore.collection('telemetry').doc()
        : _firestore.collection('telemetry').doc(reading.readingId);

    // Force Timestamp + isSimulated=true so Firestore ordering and Security Rules pass.
    final data = Map<String, dynamic>.from(reading.toJson())
      ..['readingId'] = docRef.id
      ..['isSimulated'] = true
      ..['timestamp'] = Timestamp.fromDate(reading.timestamp);

    await docRef.set(data);
  }
}
