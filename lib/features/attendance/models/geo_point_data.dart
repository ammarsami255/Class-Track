import 'dart:math' as math;

/// Pure-Dart geographic coordinates stored as `{latitude, longitude}` maps in Firestore.
class GeoPointData {
  final double latitude;
  final double longitude;

  const GeoPointData({
    required this.latitude,
    required this.longitude,
  });

  /// Computes great-circle distance in meters using the Haversine formula.
  double distanceMetersTo(GeoPointData other) {
    const double earthRadiusMeters = 6371000.0;
    final double dLat = _toRadians(other.latitude - latitude);
    final double dLon = _toRadians(other.longitude - longitude);
    final double lat1 = _toRadians(latitude);
    final double lat2 = _toRadians(other.latitude);

    final double a =
        math.pow(math.sin(dLat / 2), 2) +
        math.cos(lat1) * math.cos(lat2) * math.pow(math.sin(dLon / 2), 2);
    final double c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusMeters * c;
  }

  static double _toRadians(double degrees) => degrees * (math.pi / 180.0);

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'latitude': latitude,
      'longitude': longitude,
    };
  }

  factory GeoPointData.fromMap(Map<String, dynamic> map) {
    return GeoPointData(
      latitude: (map['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (map['longitude'] as num?)?.toDouble() ?? 0.0,
    );
  }
}
