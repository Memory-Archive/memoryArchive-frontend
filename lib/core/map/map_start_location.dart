import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import 'app_map_config.dart';

/// Reads the phone's position, or null when it can't (location off, or no
/// permission). With [askPermission] it may show the permission prompt.
typedef DevicePositionReader = Future<LatLng?> Function({required bool askPermission});

/// Where a map opens: the phone's position when it's available, else
/// [AppMapConfig.fallbackCenter] (Cairo). Never throws.
///
/// The Map screen calls [resolve] without `askPermission`, so opening the map
/// never pops a permission prompt: it uses the position only if location
/// access was already given. The location picker (DAW-50), where the user is
/// choosing a spot, can pass `askPermission: true`.
class MapStartLocation {
  MapStartLocation({DevicePositionReader? readPosition}) : _readPosition = readPosition ?? _readGeolocatorPosition;

  final DevicePositionReader _readPosition;

  /// How long to wait for a position fix before falling back to Cairo. The
  /// permission prompt isn't timed: the user may take their time.
  static const Duration positionTimeLimit = Duration(seconds: 5);

  Future<LatLng> resolve({bool askPermission = false}) async {
    try {
      return await _readPosition(askPermission: askPermission) ?? AppMapConfig.fallbackCenter;
    } catch (_) {
      // No fix in time, location error, or no plugin (tests): open on Cairo.
      return AppMapConfig.fallbackCenter;
    }
  }

  static Future<LatLng?> _readGeolocatorPosition({required bool askPermission}) async {
    if (!await Geolocator.isLocationServiceEnabled()) return null;
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied && askPermission) {
      permission = await Geolocator.requestPermission();
    }
    if (permission != LocationPermission.whileInUse && permission != LocationPermission.always) return null;
    // Low accuracy is enough to place the camera, and comes back faster.
    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.low, timeLimit: positionTimeLimit),
    );
    return LatLng(position.latitude, position.longitude);
  }
}
