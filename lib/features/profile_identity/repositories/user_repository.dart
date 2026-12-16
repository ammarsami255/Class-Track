import '../../authentication/models/auth_user.dart';

/// Repository contract for managing Firestore user profiles (`users/{uid}`).
abstract interface class UserRepository {
  Future<AuthUser?> getUserProfile(String uid);

  Stream<AuthUser?> watchUserProfile(String uid);

  Future<void> createUserProfile(AuthUser user);

  Future<void> updateUserProfile({
    required String uid,
    required String fullName,
    required String academicId,
  });
}
