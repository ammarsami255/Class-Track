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
  Future<LocationReading> getCurrentLocation();

  Future<bool> openLocationSettings();

  Future<bool> openAppSettings();
}

/// Production [LocationService] backed by the `geolocator` plugin.
class GeolocatorLocationService implements LocationService {
  @override
  Future<LocationReading> getCurrentLocation() async {
    final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw const LocationException(
        LocationErrorType.serviceDisabled,
        'Location services are turned off. Enable GPS to capture your position.',
      );
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied) {
      throw const LocationException(
        LocationErrorType.permissionDenied,
        'Location permission was denied. Allow access to start a session.',
      );
    }

    if (permission == LocationPermission.deniedForever) {
      throw const LocationException(
        LocationErrorType.permissionDeniedForever,
        'Location permission is permanently denied. Enable it in App Settings.',
      );
    }

    try {
      final Position position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      if (position.isMocked) {
        throw const LocationException(
          LocationErrorType.mockedLocation,
          'Mock GPS location detected. Disable mock locations to continue.',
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
    } catch (_) {
      throw const LocationException(
        LocationErrorType.unavailable,
        'Unable to read current GPS coordinates. Try again.',
      );
    }
  }

  @override
  Future<bool> openLocationSettings() => Geolocator.openLocationSettings();

  @override
  Future<bool> openAppSettings() => Geolocator.openAppSettings();
}

/// Deterministic fake [LocationService] for offline unit/widget testing.
class MockLocationService implements LocationService {
  LocationReading reading;
  LocationException? nextError;
  bool openedLocationSettings = false;
  bool openedAppSettings = false;

  MockLocationService({
    LocationReading? initialReading,
    this.nextError,
  }) : reading =
           initialReading ??
           LocationReading(
             coordinates: const GeoPointData(
               latitude: 30.0285,
               longitude: 31.4912,
             ),
             accuracyMeters: 4.0,
             capturedAt: DateTime.utc(2026, 12, 16, 12, 0),
           );

  @override
  Future<LocationReading> getCurrentLocation() async {
    if (nextError != null) {
      throw nextError!;
    }
    if (reading.isMocked) {
      throw const LocationException(
        LocationErrorType.mockedLocation,
        'Mock GPS location detected. Disable mock locations to continue.',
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
}
