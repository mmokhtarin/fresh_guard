// Requirements: FR-07, FR-08, FR-09 | NFR-06 (mockable interface), NFR-SUS-04
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/incident_log.dart';

/// Abstract contract for the Firestore `incidents` collection so
/// [IncidentProvider] can be unit-tested without live Firebase.
abstract class IIncidentRepository {
  /// Newest-first stream of incidents (12-month audit log, UI-04).
  Stream<List<IncidentLog>> watchIncidents();

  /// The incident of [roomId] that is not yet resolved (Open or
  /// Acknowledged), or `null` when the room has no active breach.
  Future<IncidentLog?> findActiveIncident(String roomId);

  /// Reserves a new document id. Synchronous so it also works offline.
  String newIncidentId();

  Future<void> createIncident(IncidentLog log);

  Future<void> updateIncident(IncidentLog log);
}

/// Builds the Firestore map of [log].
///
/// Dates become Firestore `Timestamp`s (so 12-month queries work) and null or
/// empty fields are dropped. A merge-write from this module therefore never
/// erases the `ai*` fields that the AI module saves on the same document.
Map<String, dynamic> buildIncidentPayload(IncidentLog log) {
  final data = log.toJson();
  data['startTime'] = Timestamp.fromDate(log.startTime);
  final acknowledgedAt = log.acknowledgedAt;
  if (acknowledgedAt != null) {
    data['acknowledgedAt'] = Timestamp.fromDate(acknowledgedAt);
  }
  final resolvedAt = log.resolvedAt;
  if (resolvedAt != null) {
    data['resolvedAt'] = Timestamp.fromDate(resolvedAt);
  }
  data.removeWhere(
    (key, value) => value == null || (value is List && value.isEmpty),
  );
  return data;
}

/// Cloud Firestore implementation of [IIncidentRepository].
class FirestoreIncidentRepository implements IIncidentRepository {
  static const String _collectionName = 'incidents';
  static const int _maxIncidentsInList = 200;

  /// How long a write may wait for the server before we carry on.
  ///
  /// Offline, Firestore applies a write to its local cache at once and queues
  /// it, but the returned future only completes after the server confirms.
  /// Waiting forever would freeze breach evaluation inside insulated cold
  /// rooms, so we wait briefly and rely on the queue (NFR-SUS-04).
  static const Duration offlineWriteGrace = Duration(seconds: 3);

  final FirebaseFirestore _firestore;

  FirestoreIncidentRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _incidentsRef =>
      _firestore.collection(_collectionName);

  @override
  Stream<List<IncidentLog>> watchIncidents() {
    return _incidentsRef
        .orderBy('startTime', descending: true)
        .limit(_maxIncidentsInList)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => IncidentLog.fromJson(doc.data(), doc.id))
              .toList(),
        );
  }

  @override
  Future<IncidentLog?> findActiveIncident(String roomId) async {
    final snapshot = await _incidentsRef
        .where('roomId', isEqualTo: roomId)
        .where(
          'status',
          whereIn: [IncidentStatus.open, IncidentStatus.acknowledged],
        )
        .limit(1)
        .get();
    if (snapshot.docs.isEmpty) return null;
    final doc = snapshot.docs.first;
    return IncidentLog.fromJson(doc.data(), doc.id);
  }

  @override
  String newIncidentId() => _incidentsRef.doc().id;

  @override
  Future<void> createIncident(IncidentLog log) {
    return _write(
      _incidentsRef.doc(log.incidentId).set(buildIncidentPayload(log)),
    );
  }

  @override
  Future<void> updateIncident(IncidentLog log) {
    return _write(
      _incidentsRef
          .doc(log.incidentId)
          .set(buildIncidentPayload(log), SetOptions(merge: true)),
    );
  }

  Future<void> _write(Future<void> write) async {
    try {
      await write.timeout(offlineWriteGrace);
    } on TimeoutException {
      // Offline: the write is queued locally and syncs when back online.
    }
  }
}
