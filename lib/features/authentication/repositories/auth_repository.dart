import '../models/auth_user.dart';

/// Domain exception surfaced by authentication repository operations.
class AuthException implements Exception {
  final String message;

  const AuthException(this.message);

  @override
  String toString() => message;
}

/// Abstract authentication contract decoupling ViewModels from Firebase Auth.
abstract interface class AuthRepository {
  AuthUser? get currentUser;

  Future<AuthUser?> restoreCurrentUser();

  Future<AuthUser> signIn({
    required String email,
    required String password,
    UserRole? roleHint,
  });

  Future<AuthUser> signUp({
    required String fullName,
    required String academicId,
    required String email,
    required String password,
    required UserRole role,
  });

  Future<void> sendPasswordResetEmail(String email);

  Future<void> signOut();
}
