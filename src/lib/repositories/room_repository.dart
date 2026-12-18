import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/cold_room.dart';

/// Abstract contract for cold room profile and threshold storage (FR-02, FR-03).
abstract class IRoomRepository {
  Stream<List<ColdRoom>> watchRooms();
  Future<void> saveRoom(ColdRoom room);
  Future<void> updateThresholds(String roomId, Map<String, dynamic> limits);
}

/// Cloud Firestore implementation of [IRoomRepository].
class FirestoreRoomRepository implements IRoomRepository {
  final FirebaseFirestore _firestore;

  FirestoreRoomRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  @override
  Stream<List<ColdRoom>> watchRooms() {
    return _firestore.collection('rooms').snapshots().map((snapshot) {
      return snapshot.docs
          .map((doc) => ColdRoom.fromJson(doc.data(), doc.id))
          .toList();
    });
  }

  @override
  Future<void> saveRoom(ColdRoom room) async {
    final docRef = room.roomId.isEmpty
        ? _firestore.collection('rooms').doc()
        : _firestore.collection('rooms').doc(room.roomId);

    final data = room.toJson()..['roomId'] = docRef.id;
    await docRef.set(data, SetOptions(merge: true));
  }

  @override
  Future<void> updateThresholds(
    String roomId,
    Map<String, dynamic> limits,
  ) async {
    await _firestore.collection('rooms').doc(roomId).update(limits);
  }
}
