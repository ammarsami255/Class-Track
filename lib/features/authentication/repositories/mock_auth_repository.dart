import '../../../core/services/mock_classtrack_store.dart';
import '../models/auth_user.dart';
import 'auth_repository.dart';

/// Mock [AuthRepository] backed by [MockClassTrackStore] for UI and unit testing.
class MockAuthRepository implements AuthRepository {
  final MockClassTrackStore _store;
  final Duration simulatedLatency;

  MockAuthRepository(
    this._store, {
    this.simulatedLatency = const Duration(milliseconds: 220),
  });

  @override
  AuthUser? get currentUser => _store.currentUser;

  @override
  Future<AuthUser?> restoreCurrentUser() async {
    return _store.currentUser;
  }

  @override
  Future<AuthUser> signIn({
    required String email,
    required String password,
    UserRole? roleHint,
  }) async {
    if (simulatedLatency > Duration.zero) {
      await Future<void>.delayed(simulatedLatency);
    }

    final String normalizedEmail = email.trim().toLowerCase();
    final StoredAccount? account = _store.findAccount(normalizedEmail);
    if (account == null) {
      throw AuthException(
        'No ClassTrack account found for $normalizedEmail. Switch to Sign Up to register.',
      );
    }

    if (!account.matchesPassword(password)) {
      throw const AuthException('Incorrect password. Please try again.');
    }

    if (roleHint != null && account.user.role != roleHint) {
      throw AuthException(
        'Incorrect email for ${roleHint.displayLabel.toLowerCase()} sign-in. '
        'This account is registered as a ${account.user.role.displayLabel.toLowerCase()}.',
      );
    }

    _store.currentUser = account.user;
    return account.user;
  }

  @override
  Future<AuthUser> signUp({
    required String fullName,
    required String academicId,
    required String email,
    required String password,
    required UserRole role,
  }) async {
    if (simulatedLatency > Duration.zero) {
      await Future<void>.delayed(simulatedLatency);
    }

    final String normalizedEmail = email.trim().toLowerCase();
    if (_store.findAccount(normalizedEmail) != null) {
      throw const AuthException(
        'An account with this university email already exists.',
      );
    }

    final String cleanId = academicId.trim();
    final AuthUser created = AuthUser(
      uid: '${role.name}_${DateTime.now().microsecondsSinceEpoch}',
      fullName: fullName.trim(),
      role: role,
      academicId: cleanId,
      email: normalizedEmail,
      createdAt: DateTime.now(),
    );

    _store.registerAccount(created, password);
    return created;
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    if (simulatedLatency > Duration.zero) {
      await Future<void>.delayed(simulatedLatency);
    }

    final String normalizedEmail = email.trim().toLowerCase();
    if (normalizedEmail.isEmpty || !normalizedEmail.contains('@')) {
      throw const AuthException('Enter a valid university email address.');
    }
  }

  @override
  Future<void> signOut() async {
    if (simulatedLatency > Duration.zero) {
      await Future<void>.delayed(const Duration(milliseconds: 120));
    }
    _store.currentUser = null;
  }
}
