import '../../features/profile_identity/models/device_permission_item.dart';

/// Abstraction over device runtime permission checks (GPS Location and Camera).
abstract interface class DevicePermissionsService {
  Future<List<DevicePermissionItem>> getPermissions();

  Future<DevicePermissionItem> requestPermission(DevicePermissionType type);
}

/// Default mock implementation reflecting granted device permissions for UI & testing.
class MockDevicePermissionsService implements DevicePermissionsService {
  final Map<DevicePermissionType, DevicePermissionStatus> _statuses =
      <DevicePermissionType, DevicePermissionStatus>{
    DevicePermissionType.location: DevicePermissionStatus.granted,
    DevicePermissionType.camera: DevicePermissionStatus.granted,
  };

  @override
  Future<List<DevicePermissionItem>> getPermissions() async {
    return <DevicePermissionItem>[
      DevicePermissionItem(
        type: DevicePermissionType.location,
        title: 'Location Services',
        subtitle: 'Required for GPS attendance',
        status: _statuses[DevicePermissionType.location]!,
      ),
      DevicePermissionItem(
        type: DevicePermissionType.camera,
        title: 'Camera Access',
        subtitle: 'Used for class QR scanning',
        status: _statuses[DevicePermissionType.camera]!,
      ),
    ];
  }

  @override
  Future<DevicePermissionItem> requestPermission(
    DevicePermissionType type,
  ) async {
    _statuses[type] = DevicePermissionStatus.granted;
    final List<DevicePermissionItem> all = await getPermissions();
    return all.firstWhere((DevicePermissionItem item) => item.type == type);
  }
}
