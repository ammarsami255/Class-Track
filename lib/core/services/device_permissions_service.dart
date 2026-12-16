import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:permission_handler/permission_handler.dart';

import '../../features/profile_identity/models/device_permission_item.dart';

/// Abstraction over device runtime permission checks (GPS Location and Camera).
abstract interface class DevicePermissionsService {
  Future<List<DevicePermissionItem>> getPermissions();

  Future<DevicePermissionItem> requestPermission(DevicePermissionType type);

  Future<bool> openSettings() async => false;
}

/// Production OS permission service backed by `permission_handler`.
class NativeDevicePermissionsService implements DevicePermissionsService {
  Permission get _locationPermission =>
      kIsWeb ? Permission.location : Permission.locationWhenInUse;

  Future<DevicePermissionStatus> _safeStatus(Permission permission) async {
    try {
      final PermissionStatus status = await permission.status;
      return status.isGranted
          ? DevicePermissionStatus.granted
          : DevicePermissionStatus.denied;
    } catch (_) {
      return DevicePermissionStatus.denied;
    }
  }

  @override
  Future<List<DevicePermissionItem>> getPermissions() async {
    final DevicePermissionStatus locationStatus =
        await _safeStatus(_locationPermission);
    final DevicePermissionStatus cameraStatus =
        await _safeStatus(Permission.camera);

    return <DevicePermissionItem>[
      DevicePermissionItem(
        type: DevicePermissionType.location,
        title: 'Location Services',
        subtitle: 'Required for GPS attendance',
        status: locationStatus,
      ),
      DevicePermissionItem(
        type: DevicePermissionType.camera,
        title: 'Camera Access',
        subtitle: 'Used for class QR scanning',
        status: cameraStatus,
      ),
    ];
  }

  @override
  Future<DevicePermissionItem> requestPermission(
    DevicePermissionType type,
  ) async {
    final Permission target = type == DevicePermissionType.location
        ? _locationPermission
        : Permission.camera;
    try {
      final PermissionStatus result = await target.request();
      if (!kIsWeb && result.isPermanentlyDenied) {
        await openAppSettings();
      }
    } catch (_) {
      // Unsupported browser/desktop permission prompt degrades gracefully.
    }
    final List<DevicePermissionItem> all = await getPermissions();
    return all.firstWhere((DevicePermissionItem item) => item.type == type);
  }

  @override
  Future<bool> openSettings() async {
    try {
      return await openAppSettings();
    } catch (_) {
      return false;
    }
  }
}

/// Default mock implementation reflecting granted device permissions for UI & testing.
class MockDevicePermissionsService implements DevicePermissionsService {
  final Map<DevicePermissionType, DevicePermissionStatus> _statuses;

  MockDevicePermissionsService({
    DevicePermissionStatus locationStatus = DevicePermissionStatus.granted,
    DevicePermissionStatus cameraStatus = DevicePermissionStatus.granted,
  }) : _statuses = <DevicePermissionType, DevicePermissionStatus>{
         DevicePermissionType.location: locationStatus,
         DevicePermissionType.camera: cameraStatus,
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

  @override
  Future<bool> openSettings() async => true;
}
