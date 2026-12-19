import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../core/errors/app_exceptions.dart';
import '../models/app_user.dart';

/// Abstract contract for authentication and RBAC role lookup (FR-01).
abstract class IAuthRepository {
  Future<AppUser> signIn(String email, String password);
  Future<void> signOut();
  Future<AppUser?> getCurrentUser();
}

/// Firebase Auth and Cloud Firestore implementation of [IAuthRepository].
class FirebaseAuthRepository implements IAuthRepository {
  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  FirebaseAuthRepository({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _firestore = firestore ?? FirebaseFirestore.instance;

  @override
  Future<AppUser> signIn(String email, String password) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final uid = credential.user?.uid;
      if (uid == null) {
        throw const AuthException('Unable to retrieve authenticated user ID.');
      }

      final doc = await _firestore.collection('users').doc(uid).get();
      if (!doc.exists || doc.data() == null) {
        throw const AuthException(
          'User role profile not found. Contact your Facility Manager.',
        );
      }

      return AppUser.fromJson(doc.data()!, uid);
    } on FirebaseAuthException catch (e) {
      if (e.code == 'network-request-failed') {
        throw const NetworkException(
          'Network unavailable. Check your Wi-Fi or mobile data.',
        );
      }
      throw const AuthException('Invalid email or password.');
    } on AppException {
      rethrow;
    } catch (_) {
      throw const NetworkException(
        'Network unavailable. Check your Wi-Fi or mobile data.',
      );
    }
  }

  @override
  Future<void> signOut() async {
    await _auth.signOut();
  }

  @override
  Future<AppUser?> getCurrentUser() async {
    final user = _auth.currentUser;
    if (user == null) return null;

    final doc = await _firestore.collection('users').doc(user.uid).get();
    if (!doc.exists || doc.data() == null) return null;
    return AppUser.fromJson(doc.data()!, user.uid);
  }
}
