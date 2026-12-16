import '../../../core/services/device_permissions_service.dart';
import '../../authentication/models/auth_user.dart';
import '../../authentication/repositories/auth_repository.dart';
import '../models/device_permission_item.dart';
import 'profile_repository.dart';
import 'user_repository.dart';

/// Firebase-backed [ProfileRepository] delegating profile fetches to [UserRepository]
/// and session actions to [AuthRepository].
class FirebaseProfileRepository implements ProfileRepository {
  final AuthRepository _authRepository;
  final UserRepository _userRepository;
  final DevicePermissionsService _permissionsService;

  FirebaseProfileRepository(
    this._authRepository,
    this._userRepository,
    this._permissionsService,
  );

  @override
  Future<AuthUser?> getCurrentProfile() async {
    final AuthUser? cached = _authRepository.currentUser;
    if (cached != null) {
      final AuthUser? fresh = await _userRepository.getUserProfile(cached.uid);
      return fresh ?? cached;
    }
    return _authRepository.restoreCurrentUser();
  }

  @override
  Future<List<DevicePermissionItem>> getDevicePermissions() {
    return _permissionsService.getPermissions();
  }

  @override
  Future<DevicePermissionItem> requestPermission(DevicePermissionType type) {
    return _permissionsService.requestPermission(type);
  }

  @override
  Future<void> signOut() {
    return _authRepository.signOut();
  }
}
