import 'package:firebase_auth/firebase_auth.dart';

import '../../profile_identity/repositories/user_repository.dart';
import '../models/auth_user.dart';
import 'auth_repository.dart';

/// Firebase Authentication + Firestore profile implementation of [AuthRepository].
class FirebaseAuthRepository implements AuthRepository {
  final FirebaseAuth _firebaseAuth;
  final UserRepository _userRepository;

  AuthUser? _cachedUser;

  FirebaseAuthRepository(this._firebaseAuth, this._userRepository);

  @override
  AuthUser? get currentUser => _cachedUser;

  @override
  Future<AuthUser?> restoreCurrentUser() async {
    final User? firebaseUser = _firebaseAuth.currentUser;
    if (firebaseUser == null) {
      _cachedUser = null;
      return null;
    }

    final AuthUser? profile =
        await _userRepository.getUserProfile(firebaseUser.uid);
    if (profile == null) {
      await _firebaseAuth.signOut();
      _cachedUser = null;
      return null;
    }

    _cachedUser = profile;
    return profile;
  }

  @override
  Future<AuthUser> signIn({
    required String email,
    required String password,
    UserRole? roleHint,
  }) async {
    try {
      final UserCredential credential = await _firebaseAuth
          .signInWithEmailAndPassword(
            email: email.trim().toLowerCase(),
            password: password,
          );

      final User? firebaseUser = credential.user;
      if (firebaseUser == null) {
        throw const AuthException('Unable to complete sign in.');
      }

      final AuthUser? profile =
          await _userRepository.getUserProfile(firebaseUser.uid);
      if (profile == null) {
        await _firebaseAuth.signOut();
        _cachedUser = null;
        throw const AuthException(
          'Your academic profile was not found in Firestore. Please create an account.',
        );
      }

      if (roleHint != null && profile.role != roleHint) {
        await _firebaseAuth.signOut();
        _cachedUser = null;
        throw AuthException(
          'Incorrect email for ${roleHint.displayLabel.toLowerCase()} sign-in. '
          'This account is registered as a ${profile.role.displayLabel.toLowerCase()}.',
        );
      }

      _cachedUser = profile;
      return profile;
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapAuthError(e));
    } on FirebaseException catch (e) {
      throw AuthException(
        e.message ?? 'Unable to load your profile from Firestore.',
      );
    }
  }

  @override
  Future<AuthUser> signUp({
    required String fullName,
    required String academicId,
    required String email,
    required String password,
    required UserRole role,
  }) async {
    final String normalizedEmail = email.trim().toLowerCase();
    final String cleanName = fullName.trim();
    final String cleanId = academicId.trim();

    User? createdFirebaseUser;
    try {
      final UserCredential credential = await _firebaseAuth
          .createUserWithEmailAndPassword(
            email: normalizedEmail,
            password: password,
          );
      createdFirebaseUser = credential.user;
      if (createdFirebaseUser == null) {
        throw const AuthException('Unable to create user account.');
      }

      await createdFirebaseUser.updateDisplayName(cleanName);

      final AuthUser profile = AuthUser(
        uid: createdFirebaseUser.uid,
        fullName: cleanName,
        role: role,
        academicId: cleanId,
        email: normalizedEmail,
      );

      await _userRepository.createUserProfile(profile);
      _cachedUser = profile;
      return profile;
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapAuthError(e));
    } on FirebaseException catch (e) {
      if (createdFirebaseUser != null) {
        try {
          await createdFirebaseUser.delete();
        } catch (_) {
          await _firebaseAuth.signOut();
        }
      }
      throw AuthException(
        e.message ?? 'Unable to save your academic profile.',
      );
    }
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _firebaseAuth.sendPasswordResetEmail(
        email: email.trim().toLowerCase(),
      );
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapAuthError(e));
    }
  }

  @override
  Future<void> signOut() async {
    await _firebaseAuth.signOut();
    _cachedUser = null;
  }

  String _mapAuthError(FirebaseAuthException error) {
    return switch (error.code) {
      'invalid-email' => 'Enter a valid university email address.',
      'user-not-found' ||
      'wrong-password' ||
      'invalid-credential' => 'Incorrect university email or password.',
      'email-already-in-use' =>
        'An account with this university email already exists.',
      'weak-password' => 'Password must be at least 6 characters.',
      'user-disabled' => 'This account has been disabled.',
      'too-many-requests' =>
        'Too many attempts. Please wait a moment before trying again.',
      'network-request-failed' =>
        'Network error. Check your internet connection and try again.',
      _ => error.message ?? 'Authentication failed. Please try again.',
    };
  }
}
