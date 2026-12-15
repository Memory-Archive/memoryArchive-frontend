import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

/// The one map setup every map in the app uses: the Map screen (DAW-74) and
/// the location picker (DAW-50). Draw maps with `AppMap`, which reads these,
/// instead of building a `FlutterMap` by hand.
abstract final class AppMapConfig {
  /// OpenStreetMap tiles (free, no key).
  static const String tileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

  /// OSM's tile policy asks for a real User-Agent, which flutter_map builds
  /// from this package name.
  static const String userAgentPackageName = 'com.dawenha.app';

  /// Credit OSM asks for on every map that shows its tiles.
  static const String attribution = 'OpenStreetMap contributors';

  /// Where a map opens when the phone's position isn't available.
  static const LatLng fallbackCenter = LatLng(30.0444, 31.2357); // Cairo

  /// Zoom for a map that opens on one point (the phone's position or
  /// [fallbackCenter]): about a city.
  static const double initialZoom = 12;

  /// Pan, zoom and fling, but no rotating: north stays up.
  static const int interactionFlags = InteractiveFlag.all & ~InteractiveFlag.rotate;
}
