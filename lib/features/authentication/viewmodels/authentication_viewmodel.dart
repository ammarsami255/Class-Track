import 'package:flutter/foundation.dart';

import '../models/auth_user.dart';
import '../repositories/auth_repository.dart';

enum AuthMode { signIn, signUp }

/// ViewModel managing Authentication screen state and user session transitions.
class AuthenticationViewModel extends ChangeNotifier {
  final AuthRepository _repository;

  AuthenticationViewModel(this._repository)
      : _currentUser = _repository.currentUser;

  AuthMode _mode = AuthMode.signIn;
  UserRole _selectedRole = UserRole.student;
  bool _isPasswordObscured = true;
  bool _isLoading = false;
  String? _errorMessage;
  String? _infoMessage;
  AuthUser? _currentUser;

  AuthMode get mode => _mode;
  bool get isSignUp => _mode == AuthMode.signUp;
  UserRole get selectedRole => _selectedRole;
  bool get isPasswordObscured => _isPasswordObscured;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String? get infoMessage => _infoMessage;
  AuthUser? get currentUser => _currentUser;

  String get submitButtonLabel =>
      isSignUp ? 'Create Account' : 'Sign In to ClassTrack';

  /// Restores an existing Firebase Auth session and loads its Firestore role/profile.
  Future<AuthUser?> restoreSession() async {
    try {
      final AuthUser? restored = await _repository.restoreCurrentUser();
      if (restored != null) {
        _currentUser = restored;
        _selectedRole = restored.role;
        notifyListeners();
      }
      return restored;
    } catch (_) {
      return null;
    }
  }

  void switchMode(AuthMode nextMode) {
    if (_mode == nextMode) return;
    _mode = nextMode;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();
  }

  void selectRole(UserRole role) {
    if (_selectedRole == role) return;
    _selectedRole = role;
    _errorMessage = null;
    notifyListeners();
  }

  void togglePasswordVisibility() {
    _isPasswordObscured = !_isPasswordObscured;
    notifyListeners();
  }

  void clearFeedback() {
    if (_errorMessage == null && _infoMessage == null) return;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();
  }

  String? validateFullName(String? value) {
    if (!isSignUp) return null;
    final String trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Enter your full name.';
    }
    if (trimmed.length < 3) {
      return 'Full name must be at least 3 characters.';
    }
    return null;
  }

  String? validateAcademicId(String? value) {
    if (!isSignUp) return null;
    final String trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Enter your ${_selectedRole.academicIdLabel}.';
    }
    if (trimmed.length < 4) {
      return '${_selectedRole.academicIdLabel} looks too short.';
    }
    return null;
  }

  String? validateEmail(String? value) {
    final String trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Enter your university email.';
    }
    final RegExp emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
    if (!emailRegex.hasMatch(trimmed)) {
      return 'Enter a valid university email address.';
    }
    return null;
  }

  String? validatePassword(String? value) {
    final String raw = value ?? '';
    if (raw.isEmpty) {
      return 'Enter your password.';
    }
    if (raw.length < 6) {
      return 'Password must be at least 6 characters.';
    }
    return null;
  }

  Future<AuthUser?> signIn({
    required String email,
    required String password,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();

    try {
      final AuthUser user = await _repository.signIn(
        email: email,
        password: password,
        roleHint: _selectedRole,
      );
      _currentUser = user;
      _selectedRole = user.role;
      return user;
    } on AuthException catch (e) {
      _errorMessage = e.message;
      return null;
    } catch (_) {
      _errorMessage = 'Unable to sign in right now. Please try again.';
      return null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<AuthUser?> signUp({
    required String fullName,
    required String academicId,
    required String email,
    required String password,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();

    try {
      final AuthUser user = await _repository.signUp(
        fullName: fullName,
        academicId: academicId,
        email: email,
        password: password,
        role: _selectedRole,
      );
      _currentUser = user;
      return user;
    } on AuthException catch (e) {
      _errorMessage = e.message;
      return null;
    } catch (_) {
      _errorMessage = 'Unable to create your account. Please try again.';
      return null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> sendPasswordReset(String email) async {
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();

    try {
      await _repository.sendPasswordResetEmail(email);
      _infoMessage =
          'Password reset instructions sent to ${email.trim().toLowerCase()}.';
      notifyListeners();
      return true;
    } on AuthException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    } catch (_) {
      _errorMessage = 'Unable to send reset email right now.';
      notifyListeners();
      return false;
    }
  }

  Future<void> signOut() async {
    _isLoading = true;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();

    try {
      await _repository.signOut();
      _currentUser = null;
      _mode = AuthMode.signIn;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Resets mode and transient feedback after signing out from another screen.
  void resetSessionState() {
    _currentUser = null;
    _mode = AuthMode.signIn;
    _errorMessage = null;
    _infoMessage = null;
    _isPasswordObscured = true;
    notifyListeners();
  }
}
