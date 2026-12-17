import 'dart:async';

import 'package:geolocator/geolocator.dart';

import '../../features/attendance/models/geo_point_data.dart';

/// Categorized GPS/location acquisition errors matching ClassTrack edge cases.
enum LocationErrorType {
  serviceDisabled,
  permissionDenied,
  permissionDeniedForever,
  mockedLocation,
  unavailable,
}

/// Domain exception raised by [LocationService] implementations.
class LocationException implements Exception {
  final LocationErrorType type;
  final String message;

  const LocationException(this.type, this.message);

  @override
  String toString() => message;
}

/// Snapshot of a captured device GPS position and reported horizontal accuracy.
class LocationReading {
  final GeoPointData coordinates;
  final double accuracyMeters;
  final bool isMocked;
  final DateTime capturedAt;

  const LocationReading({
    required this.coordinates,
    required this.accuracyMeters,
    this.isMocked = false,
    required this.capturedAt,
  });

  String get accuracyBadgeLabel => '±${accuracyMeters.round()}m · Ready';
}

/// Abstract GPS location service decoupling ViewModels from native location plugins.
abstract interface class LocationService {
  static const String serviceDisabledMessage =
      'Location Services are disabled. Please turn on GPS to continue.';

  static const String permissionDeniedMessage =
      'Location permission was denied. Allow access to continue.';

  static const String permissionDeniedForeverMessage =
      'Location permission is permanently denied. Enable it in App Settings.';

  static const String unavailableMessage =
      'Unable to read current GPS coordinates. Try again.';

  static const String mockedLocationMessage =
      'Mock GPS location detected. Disable mock locations to continue.';

  /// Broadcast stream emitting `true` whenever device Location Services become
  /// enabled, and `false` whenever they become disabled.
  Stream<bool> get serviceStatusStream;

  /// Broadcast stream emitting when the app returns to foreground so active
  /// ViewModels can re-verify Location Services and permissions cleanly.
  Stream<void> get onForegroundResume;

  /// Latest known device Location Services status (`true` enabled, `false` disabled).
  bool get isServiceEnabled;

  /// Queries platform Location Services status and broadcasts state changes.
  Future<bool> isLocationServiceEnabled();

  /// Refreshes platform Location Services status without mutating cached fixes.
  Future<bool> refreshServiceStatus();

  /// Notifies active consumers when the app returns from background / OS Settings.
  Future<void> handleAppResumed();

  /// Verifies both Location Services and permission without triggering OS prompts.
  /// Returns `null` when both GPS service and permission are usable.
  Future<LocationErrorType?> checkAccessWithoutPrompt();

  Future<LocationReading> getCurrentLocation();

  Future<bool> openLocationSettings();

  Future<bool> openAppSettings();

  void dispose();

  static String messageForError(LocationErrorType type) {
    return switch (type) {
      LocationErrorType.serviceDisabled => serviceDisabledMessage,
      LocationErrorType.permissionDenied => permissionDeniedMessage,
      LocationErrorType.permissionDeniedForever => permissionDeniedForeverMessage,
      LocationErrorType.mockedLocation => mockedLocationMessage,
      LocationErrorType.unavailable => unavailableMessage,
    };
  }
}

/// Production [LocationService] backed by the `geolocator` plugin and
/// centralized `Geolocator.getServiceStatusStream()` monitoring.
class GeolocatorLocationService implements LocationService {
  final StreamController<bool> _serviceStatusController =
      StreamController<bool>.broadcast();
  final StreamController<void> _foregroundResumeController =
      StreamController<void>.broadcast();

  StreamSubscription<ServiceStatus>? _platformStatusSub;
  bool _isServiceEnabled = true;
  bool _hasCheckedInitialStatus = false;
  bool _monitoringAttached = false;
  bool _isDisposed = false;

  void _ensureMonitoringAttached() {
    if (_monitoringAttached || _isDisposed) return;
    _monitoringAttached = true;
    try {
      _platformStatusSub = Geolocator.getServiceStatusStream().listen(
        (ServiceStatus status) {
          _applyServiceEnabled(status == ServiceStatus.enabled);
        },
        onError: (_) {
          // Platforms without native service-status push (e.g. Web) continue via
          // explicit checks and lifecycle resume polling.
        },
        cancelOnError: false,
      );
    } catch (_) {
      // Web / desktop throw UnsupportedError / UnimplementedError synchronously.
    }
    unawaited(refreshServiceStatus());
  }

  void _applyServiceEnabled(bool enabled) {
    if (_isDisposed) return;
    final bool shouldBroadcast =
        (!_hasCheckedInitialStatus && !enabled) ||
        (_hasCheckedInitialStatus && _isServiceEnabled != enabled);
    _isServiceEnabled = enabled;
    _hasCheckedInitialStatus = true;
    if (shouldBroadcast && !_serviceStatusController.isClosed) {
      _serviceStatusController.add(enabled);
    }
  }

  @override
  Stream<bool> get serviceStatusStream {
    _ensureMonitoringAttached();
    return _serviceStatusController.stream;
  }

  @override
  Stream<void> get onForegroundResume {
    _ensureMonitoringAttached();
    return _foregroundResumeController.stream;
  }

  @override
  bool get isServiceEnabled => _isServiceEnabled;

  @override
  Future<bool> isLocationServiceEnabled() async {
    _ensureMonitoringAttached();
    try {
      final bool enabled = await Geolocator.isLocationServiceEnabled();
      _applyServiceEnabled(enabled);
      return enabled;
    } catch (_) {
      return _isServiceEnabled;
    }
  }

  @override
  Future<bool> refreshServiceStatus() => isLocationServiceEnabled();

  @override
  Future<void> handleAppResumed() async {
    _ensureMonitoringAttached();
    await refreshServiceStatus();
    if (!_isDisposed && !_foregroundResumeController.isClosed) {
      _foregroundResumeController.add(null);
    }
  }

  @override
  Future<LocationErrorType?> checkAccessWithoutPrompt() async {
    final bool enabled = await isLocationServiceEnabled();
    if (!enabled) {
      return LocationErrorType.serviceDisabled;
    }

    try {
      final LocationPermission permission = await Geolocator.checkPermission();
      return switch (permission) {
        LocationPermission.always ||
        LocationPermission.whileInUse => null,
        LocationPermission.denied => LocationErrorType.permissionDenied,
        LocationPermission.deniedForever =>
          LocationErrorType.permissionDeniedForever,
        LocationPermission.unableToDetermine => LocationErrorType.unavailable,
      };
    } catch (_) {
      return LocationErrorType.unavailable;
    }
  }

  @override
  Future<LocationReading> getCurrentLocation() async {
    final bool serviceEnabled = await isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw const LocationException(
        LocationErrorType.serviceDisabled,
        LocationService.serviceDisabledMessage,
      );
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied) {
      throw const LocationException(
        LocationErrorType.permissionDenied,
        LocationService.permissionDeniedMessage,
      );
    }

    if (permission == LocationPermission.deniedForever) {
      throw const LocationException(
        LocationErrorType.permissionDeniedForever,
        LocationService.permissionDeniedForeverMessage,
      );
    }

    try {
      final Position position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );
      final bool stillEnabled = await isLocationServiceEnabled();
      if (!stillEnabled) {
        throw const LocationException(
          LocationErrorType.serviceDisabled,
          LocationService.serviceDisabledMessage,
        );
      }
      if (position.isMocked) {
        throw const LocationException(
          LocationErrorType.mockedLocation,
          LocationService.mockedLocationMessage,
        );
      }
      return LocationReading(
        coordinates: GeoPointData(
          latitude: position.latitude,
          longitude: position.longitude,
        ),
        accuracyMeters: position.accuracy,
        isMocked: position.isMocked,
        capturedAt: DateTime.now(),
      );
    } on LocationException {
      rethrow;
    } on LocationServiceDisabledException {
      _applyServiceEnabled(false);
      throw const LocationException(
        LocationErrorType.serviceDisabled,
        LocationService.serviceDisabledMessage,
      );
    } on PermissionDeniedException {
      throw const LocationException(
        LocationErrorType.permissionDenied,
        LocationService.permissionDeniedMessage,
      );
    } catch (_) {
      final bool stillEnabled = await isLocationServiceEnabled();
      if (!stillEnabled) {
        throw const LocationException(
          LocationErrorType.serviceDisabled,
          LocationService.serviceDisabledMessage,
        );
      }
      throw const LocationException(
        LocationErrorType.unavailable,
        LocationService.unavailableMessage,
      );
    }
  }

  @override
  Future<bool> openLocationSettings() async {
    try {
      return await Geolocator.openLocationSettings();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> openAppSettings() async {
    try {
      return await Geolocator.openAppSettings();
    } catch (_) {
      return false;
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    unawaited(_platformStatusSub?.cancel());
    _platformStatusSub = null;
    if (!_serviceStatusController.isClosed) {
      unawaited(_serviceStatusController.close());
    }
    if (!_foregroundResumeController.isClosed) {
      unawaited(_foregroundResumeController.close());
    }
  }
}

/// Deterministic fake [LocationService] for offline unit/widget testing.
class MockLocationService implements LocationService {
  LocationReading reading;
  LocationException? nextError;
  LocationErrorType? permissionAccessError;
  bool openedLocationSettings = false;
  bool openedAppSettings = false;
  bool _explicitServiceEnabled;
  bool _isDisposed = false;

  final StreamController<bool> _serviceStatusController =
      StreamController<bool>.broadcast();
  final StreamController<void> _foregroundResumeController =
      StreamController<void>.broadcast();

  MockLocationService({
    LocationReading? initialReading,
    this.nextError,
    this.permissionAccessError,
    bool serviceEnabled = true,
  }) : _explicitServiceEnabled = serviceEnabled,
       reading =
           initialReading ??
           LocationReading(
             coordinates: const GeoPointData(
               latitude: 30.0285,
               longitude: 31.4912,
             ),
             accuracyMeters: 4.0,
             capturedAt: DateTime.utc(2026, 12, 16, 12, 0),
           );

  bool get hasServiceStatusListeners => _serviceStatusController.hasListener;

  bool get hasForegroundResumeListeners =>
      _foregroundResumeController.hasListener;

  void emitServiceStatus(bool enabled) {
    _explicitServiceEnabled = enabled;
    if (!enabled) {
      nextError = null;
    }
    if (!_isDisposed && !_serviceStatusController.isClosed) {
      _serviceStatusController.add(enabled);
    }
  }

  void setServiceEnabledSilent(bool enabled) {
    _explicitServiceEnabled = enabled;
  }

  @override
  Stream<bool> get serviceStatusStream => _serviceStatusController.stream;

  @override
  Stream<void> get onForegroundResume => _foregroundResumeController.stream;

  @override
  bool get isServiceEnabled =>
      _explicitServiceEnabled &&
      nextError?.type != LocationErrorType.serviceDisabled;

  @override
  Future<bool> isLocationServiceEnabled() async => isServiceEnabled;

  @override
  Future<bool> refreshServiceStatus() async => isServiceEnabled;

  @override
  Future<void> handleAppResumed() async {
    if (!_isDisposed && !_foregroundResumeController.isClosed) {
      _foregroundResumeController.add(null);
    }
  }

  @override
  Future<LocationErrorType?> checkAccessWithoutPrompt() async {
    if (!isServiceEnabled) {
      return LocationErrorType.serviceDisabled;
    }
    if (permissionAccessError != null) {
      return permissionAccessError;
    }
    return nextError?.type;
  }

  @override
  Future<LocationReading> getCurrentLocation() async {
    if (!_explicitServiceEnabled) {
      throw const LocationException(
        LocationErrorType.serviceDisabled,
        LocationService.serviceDisabledMessage,
      );
    }
    if (nextError != null) {
      throw nextError!;
    }
    if (permissionAccessError != null) {
      throw LocationException(
        permissionAccessError!,
        LocationService.messageForError(permissionAccessError!),
      );
    }
    if (reading.isMocked) {
      throw const LocationException(
        LocationErrorType.mockedLocation,
        LocationService.mockedLocationMessage,
      );
    }
    return LocationReading(
      coordinates: reading.coordinates,
      accuracyMeters: reading.accuracyMeters,
      isMocked: reading.isMocked,
      capturedAt: DateTime.now(),
    );
  }

  @override
  Future<bool> openLocationSettings() async {
    openedLocationSettings = true;
    return true;
  }

  @override
  Future<bool> openAppSettings() async {
    openedAppSettings = true;
    return true;
  }

  @override
  void dispose() {
    _isDisposed = true;
    if (!_serviceStatusController.isClosed) {
      unawaited(_serviceStatusController.close());
    }
    if (!_foregroundResumeController.isClosed) {
      unawaited(_foregroundResumeController.close());
    }
  }
}
