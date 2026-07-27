import 'dart:math';

/// Pure-Dart distance math — no geolocator import here on purpose, so
/// anything that just needs to compare two lat/lng pairs (e.g. sorting a
/// job feed) doesn't have to depend on the location plugin or trigger a
/// permission prompt. Only LocationService needs geolocator, for
/// actually reading the device's current position.
class GeoUtils {
  GeoUtils._();

  static const double _earthRadiusKm = 6371;

  /// Great-circle distance between two coordinates, in kilometers.
  static double distanceKm({
    required double lat1,
    required double lon1,
    required double lat2,
    required double lon2,
  }) {
    final dLat = _degToRad(lat2 - lat1);
    final dLon = _degToRad(lon2 - lon1);
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_degToRad(lat1)) * cos(_degToRad(lat2)) * sin(dLon / 2) * sin(dLon / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return _earthRadiusKm * c;
  }

  static double _degToRad(double deg) => deg * (pi / 180);

  /// Formats a distance for display — meters under 1km, otherwise km to
  /// one decimal place. Keeps every distance label in the app consistent
  /// (e.g. "450m" vs "2.1km") instead of each screen rolling its own.
  static String format(double km) {
    if (km < 1) return '${(km * 1000).round()}m';
    return '${km.toStringAsFixed(1)}km';
  }
}