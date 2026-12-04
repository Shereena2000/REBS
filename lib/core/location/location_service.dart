import 'package:geolocator/geolocator.dart';
import '../config/app_config.dart';

sealed class LocationResult {
  const LocationResult();
}

class LocationSuccess extends LocationResult {
  final double latitude;
  final double longitude;
  const LocationSuccess(this.latitude, this.longitude);
}

/// Permission was denied, but the user can still be asked again.
class LocationPermissionDenied extends LocationResult {
  const LocationPermissionDenied();
}

/// Permission was denied permanently ("Don't ask again") — only the OS
/// Settings app can change this, in-app prompts won't work anymore.
class LocationPermissionDeniedForever extends LocationResult {
  const LocationPermissionDeniedForever();
}

/// Location services are switched off device-wide (not an app permission).
class LocationServiceDisabled extends LocationResult {
  const LocationServiceDisabled();
}

/// Permission was granted but a position still couldn't be determined
/// (e.g. no GPS fix, timed out).
class LocationUnavailable extends LocationResult {
  const LocationUnavailable();
}

/// Wraps `geolocator`. Client-side GPS/geofencing is a UX convenience only —
/// it tells the user up front whether they're in range before they waste a
/// network call. It is not a security boundary: the mock server
/// independently re-checks the submitted coordinates against the same
/// office location and radius, and can reject regardless of what this
/// service reported.
class LocationService {
  Future<LocationResult> getCurrentLocation() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return const LocationServiceDisabled();
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return const LocationPermissionDenied();
      }
    }
    if (permission == LocationPermission.deniedForever) {
      return const LocationPermissionDeniedForever();
    }

    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
      return LocationSuccess(position.latitude, position.longitude);
    } catch (_) {
      return const LocationUnavailable();
    }
  }

  double distanceToOfficeMeters(double latitude, double longitude) {
    return Geolocator.distanceBetween(
      latitude,
      longitude,
      AppConfig.officeLatitude,
      AppConfig.officeLongitude,
    );
  }
}
