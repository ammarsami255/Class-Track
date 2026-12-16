import 'package:flutter/foundation.dart';

import '../../authentication/models/auth_user.dart';
import '../models/device_permission_item.dart';
import '../repositories/profile_repository.dart';

/// ViewModel managing the Profile & Identity screen state.
class ProfileViewModel extends ChangeNotifier {
  final ProfileRepository _repository;

  ProfileViewModel(this._repository);

  AuthUser? _user;
  List<DevicePermissionItem> _permissions = const <DevicePermissionItem>[];
  bool _isLoading = false;
  bool _isSigningOut = false;
  String? _errorMessage;

  AuthUser? get user => _user;
  List<DevicePermissionItem> get permissions => _permissions;
  bool get isLoading => _isLoading;
  bool get isSigningOut => _isSigningOut;
  String? get errorMessage => _errorMessage;

  Future<void> loadProfile({AuthUser? fallbackUser}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final AuthUser? loadedUser =
          await _repository.getCurrentProfile() ?? fallbackUser;

      _user = loadedUser;
      if (_user == null) {
        _errorMessage = 'No active academic profile found.';
      } else {
        try {
          _permissions = await _repository.getDevicePermissions();
        } catch (_) {
          _permissions = const <DevicePermissionItem>[];
        }
      }
    } catch (_) {
      _errorMessage = 'Failed to load academic profile.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> requestPermission(DevicePermissionType type) async {
    try {
      final DevicePermissionItem updated =
          await _repository.requestPermission(type);
      _permissions = _permissions
          .map(
            (DevicePermissionItem item) =>
                item.type == type ? updated : item,
          )
          .toList(growable: false);
      notifyListeners();
    } catch (_) {
      _errorMessage = 'Unable to update device permission.';
      notifyListeners();
    }
  }

  Future<bool> signOut() async {
    _isSigningOut = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _repository.signOut();
      _user = null;
      return true;
    } catch (_) {
      _errorMessage = 'Unable to sign out right now.';
      return false;
    } finally {
      _isSigningOut = false;
      notifyListeners();
    }
  }
}
