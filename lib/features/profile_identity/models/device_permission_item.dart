/// Supported runtime permission types required for ClassTrack attendance flows.
enum DevicePermissionType {
  location,
  camera,
}

enum DevicePermissionStatus {
  granted,
  denied;

  String get badgeLabel => switch (this) {
    DevicePermissionStatus.granted => 'GRANTED',
    DevicePermissionStatus.denied => 'REQUIRED',
  };

  bool get isGranted => this == DevicePermissionStatus.granted;
}

/// Represents a permission status row shown on the Profile & Identity screen.
class DevicePermissionItem {
  final DevicePermissionType type;
  final String title;
  final String subtitle;
  final DevicePermissionStatus status;

  const DevicePermissionItem({
    required this.type,
    required this.title,
    required this.subtitle,
    required this.status,
  });

  DevicePermissionItem copyWith({
    DevicePermissionType? type,
    String? title,
    String? subtitle,
    DevicePermissionStatus? status,
  }) {
    return DevicePermissionItem(
      type: type ?? this.type,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      status: status ?? this.status,
    );
  }
}
