import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/utils/firestore_helpers.dart';
import '../../authentication/models/auth_user.dart';
import 'user_repository.dart';

/// Cloud Firestore implementation of [UserRepository] targeting `users/{uid}`.
class FirestoreUserRepository implements UserRepository {
  final FirebaseFirestore _firestore;

  FirestoreUserRepository(this._firestore);

  CollectionReference<Map<String, dynamic>> get _users =>
      _firestore.collection(FirestoreCollections.users);

  @override
  Future<AuthUser?> getUserProfile(String uid) async {
    final DocumentSnapshot<Map<String, dynamic>> doc =
        await _users.doc(uid).get();
    if (!doc.exists || doc.data() == null) return null;
    return AuthUser.fromMap(doc.data()!);
  }

  @override
  Stream<AuthUser?> watchUserProfile(String uid) {
    return _users.doc(uid).snapshots().map((
      DocumentSnapshot<Map<String, dynamic>> doc,
    ) {
      if (!doc.exists || doc.data() == null) return null;
      return AuthUser.fromMap(doc.data()!);
    });
  }

  @override
  Future<void> createUserProfile(AuthUser user) async {
    await _users.doc(user.uid).set(<String, dynamic>{
      'uid': user.uid,
      'fullName': user.fullName,
      'email': user.email.trim().toLowerCase(),
      'role': user.role.name,
      'academicId': user.academicId,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<void> updateUserProfile({
    required String uid,
    required String fullName,
    required String academicId,
  }) async {
    // Role, uid, and createdAt are deliberately omitted to satisfy immutable-role security rules.
    await _users.doc(uid).update(<String, dynamic>{
      'fullName': fullName.trim(),
      'academicId': academicId.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
