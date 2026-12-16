import '../../../core/services/mock_classtrack_store.dart';
import '../../authentication/models/auth_user.dart';
import 'user_repository.dart';

/// In-memory [UserRepository] backed by [MockClassTrackStore] for unit/widget tests.
class MockUserRepository implements UserRepository {
  final MockClassTrackStore _store;

  MockUserRepository(this._store);

  @override
  Future<AuthUser?> getUserProfile(String uid) async {
    for (final StoredAccount account in _store.accountsByEmail.values) {
      if (account.user.uid == uid) return account.user;
    }
    return null;
  }

  @override
  Stream<AuthUser?> watchUserProfile(String uid) async* {
    yield await getUserProfile(uid);
  }

  @override
  Future<void> createUserProfile(AuthUser user) async {
    _store.currentUser = user;
  }

  @override
  Future<void> updateUserProfile({
    required String uid,
    required String fullName,
    required String academicId,
  }) async {
    final AuthUser? current = _store.currentUser;
    if (current != null && current.uid == uid) {
      _store.currentUser = current.copyWith(
        fullName: fullName.trim(),
        academicId: academicId.trim(),
      );
    }
  }
}
