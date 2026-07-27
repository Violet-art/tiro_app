import 'package:geolocator/geolocator.dart';

/// Wraps geolocator's permission/service-check dance behind one call.
/// Returns null on any failure — services disabled, permission denied,
/// timeout, anything — rather than throwing, since location here is an
/// enhancement (sort by distance, tag a job with coordinates) and
/// should never block the underlying action (posting a job, browsing
/// the feed) if it's unavailable.
class LocationService {
  LocationService._();

  static Future<Position?> getCurrentPosition() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return null;

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) return null;
      }
      if (permission == LocationPermission.deniedForever) return null;

      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 10),
        ),
      );
    } catch (_) {
      return null;
    }
  }
}