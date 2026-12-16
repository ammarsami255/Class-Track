import '../../authentication/models/auth_user.dart';
import '../models/device_permission_item.dart';

/// Repository contract for loading user academic identity and runtime device permission states.
abstract interface class ProfileRepository {
  Future<AuthUser?> getCurrentProfile();

  Future<List<DevicePermissionItem>> getDevicePermissions();

  Future<DevicePermissionItem> requestPermission(DevicePermissionType type);

  Future<void> signOut();
}
