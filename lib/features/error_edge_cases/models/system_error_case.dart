import 'package:flutter/material.dart';

import '../../../core/services/location_service.dart';

/// All 6 standardized system recovery & edge-case states defined in
/// `stitch_classtrack_mobile_app_ui_ux_design/13_error_edge_cases/code.html`.
enum SystemErrorCase {
  gpsOff,
  gpsDenied,
  gpsPermanent,
  cameraDenied,
  noInternet,
  sessionExpired;

  /// Maps a [LocationErrorType] to its corresponding Stitch Screen 13 state.
  static SystemErrorCase fromLocationError(LocationErrorType type) {
    return switch (type) {
      LocationErrorType.serviceDisabled => SystemErrorCase.gpsOff,
      LocationErrorType.permissionDenied => SystemErrorCase.gpsDenied,
      LocationErrorType.permissionDeniedForever => SystemErrorCase.gpsPermanent,
      LocationErrorType.mockedLocation ||
      LocationErrorType.unavailable => SystemErrorCase.gpsDenied,
    };
  }

  /// Heuristic detection of offline / connectivity errors without importing `dart:io`.
  static bool isLikelyNetworkError(Object? errorOrMessage) {
    final String text = errorOrMessage.toString().toLowerCase();
    return text.contains('socket') ||
        text.contains('network') ||
        text.contains('internet') ||
        text.contains('offline') ||
        text.contains('failed host lookup') ||
        text.contains('client is offline') ||
        text.contains('connection') ||
        text.contains('unavailable');
  }

  /// Short tab label used in diagnostic / multi-state selector headers.
  String get tabLabel => switch (this) {
    SystemErrorCase.gpsOff => 'GPS Off',
    SystemErrorCase.gpsDenied => 'GPS Denied',
    SystemErrorCase.gpsPermanent => 'GPS Permanent',
    SystemErrorCase.cameraDenied => 'Camera Denied',
    SystemErrorCase.noInternet => 'No Internet',
    SystemErrorCase.sessionExpired => 'Expired',
  };

  /// Returns visual and action copy matching `13_error_edge_cases/code.html`.
  SystemErrorCaseSpec spec({
    String? courseCode,
    String? customTitle,
    String? customDescription,
  }) {
    final String resolvedClass =
        (courseCode != null && courseCode.trim().isNotEmpty)
        ? courseCode.trim()
        : 'this class';

    return switch (this) {
      SystemErrorCase.gpsOff => SystemErrorCaseSpec(
        errorCase: this,
        icon: Icons.location_off,
        title: customTitle ?? 'Location Services Disabled',
        description:
            customDescription ??
            'Turn on device GPS to verify your distance from the classroom and record attendance.',
        primaryActionLabel: 'Enable Location',
        secondaryActionLabel: 'Return to Classes',
      ),
      SystemErrorCase.gpsDenied => SystemErrorCaseSpec(
        errorCase: this,
        icon: Icons.wrong_location_outlined,
        title: customTitle ?? 'Location Permission Denied',
        description:
            customDescription ??
            'ClassTrack needs location access during active sessions to confirm you are inside the allowed radius.',
        primaryActionLabel: 'Enable Location',
        secondaryActionLabel: 'Return to Classes',
      ),
      SystemErrorCase.gpsPermanent => SystemErrorCaseSpec(
        errorCase: this,
        icon: Icons.settings_outlined,
        title: customTitle ?? 'Location Permission Required',
        description:
            customDescription ??
            'Location access was permanently denied. Allow location permissions in your device settings to continue.',
        primaryActionLabel: 'Open App Settings',
        secondaryActionLabel: 'Return to Classes',
      ),
      SystemErrorCase.cameraDenied => SystemErrorCaseSpec(
        errorCase: this,
        icon: Icons.no_photography_outlined,
        title: customTitle ?? 'Camera Permission Denied',
        description:
            customDescription ??
            'Allow camera access in device settings to scan class QR codes, or enter the join code manually.',
        primaryActionLabel: 'Open App Settings',
        secondaryActionLabel: 'Return to Classes',
      ),
      SystemErrorCase.noInternet => SystemErrorCaseSpec(
        errorCase: this,
        icon: Icons.wifi_off,
        title: customTitle ?? 'No Internet Connection',
        description:
            customDescription ??
            'Check your Wi-Fi or mobile data connection to sync attendance and quiz submissions.',
        primaryActionLabel: 'Retry',
        secondaryActionLabel: 'Return to Classes',
      ),
      SystemErrorCase.sessionExpired => SystemErrorCaseSpec(
        errorCase: this,
        icon: Icons.timer_off_outlined,
        title: customTitle ?? 'Session Expired',
        description:
            customDescription ??
            'The 120-second attendance window for $resolvedClass has closed. Contact your instructor if you missed the check-in.',
        primaryActionLabel: 'Return to Classes',
      ),
    };
  }
}

/// Immutable UI specification for a [SystemErrorCase].
class SystemErrorCaseSpec {
  final SystemErrorCase errorCase;
  final IconData icon;
  final String title;
  final String description;
  final String primaryActionLabel;
  final String? secondaryActionLabel;

  const SystemErrorCaseSpec({
    required this.errorCase,
    required this.icon,
    required this.title,
    required this.description,
    required this.primaryActionLabel,
    this.secondaryActionLabel,
  });
}
