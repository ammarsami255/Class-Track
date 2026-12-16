import '../../../core/services/device_permissions_service.dart';
import '../../../core/services/mock_classtrack_store.dart';
import '../../authentication/models/auth_user.dart';
import '../../authentication/repositories/auth_repository.dart';
import '../models/device_permission_item.dart';
import 'profile_repository.dart';

/// Mock [ProfileRepository] reading active user identity from [MockClassTrackStore]
/// and device permissions from [DevicePermissionsService].
class MockProfileRepository implements ProfileRepository {
  final MockClassTrackStore _store;
  final AuthRepository _authRepository;
  final DevicePermissionsService _permissionsService;

  MockProfileRepository(
    this._store,
    this._authRepository,
    this._permissionsService,
  );

  @override
  Future<AuthUser?> getCurrentProfile() async {
    return _store.currentUser;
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
