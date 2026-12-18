import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../sky/sky_theme.dart';
import 'app_map_config.dart';

/// The app's map: OpenStreetMap tiles (navy with blue roads in Night sky,
/// pale yellow with dark blue roads in Day sky),
/// the OSM credit, the sky's background
/// and north-up gestures, all from [AppMapConfig]. Used by the Map screen
/// (DAW-74) and the location picker (DAW-50); each adds its own layers
/// (markers, a pin) through [children].
///
/// It opens on [initialCenter] at [initialZoom], or fits [initialCameraFit]
/// when one is given (the Map screen fits its markers). For "the phone's
/// position, else Cairo", pass the center from `MapStartLocation.resolve`.
class AppMap extends StatelessWidget {
  const AppMap({
    super.key,
    this.initialCenter = AppMapConfig.fallbackCenter,
    this.initialZoom = AppMapConfig.initialZoom,
    this.initialCameraFit,
    this.mapController,
    this.onTap,
    this.onPositionChanged,
    this.children = const [],
    this.interactive = true,
  });

  final LatLng initialCenter;
  final double initialZoom;
  final CameraFit? initialCameraFit;

  /// To move the camera from outside, e.g. a "my location" button.
  final MapController? mapController;

  /// A tap on the map, with the point tapped (e.g. to drop a pin).
  final TapCallback? onTap;

  /// Every camera move (e.g. to read the point under a centre pin).
  final PositionCallback? onPositionChanged;

  /// Layers drawn over the tiles and under the OSM credit.
  final List<Widget> children;

  /// False for a still map (a preview): no pan or zoom.
  final bool interactive;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        var options = _options(tokens, initialCenter, initialZoom);
        final fit = initialCameraFit;
        final size = constraints.biggest;
        if (fit != null && size.isFinite && !size.isEmpty) {
          // flutter_map applies `initialCameraFit` only after its first frame,
          // which it draws (and loads tiles for) at the initial center and
          // zoom. Fitting here makes that first frame the fitted view, so no
          // tiles are fetched for a view nobody sees.
          final fitted = fit.fit(MapCamera.initialCamera(options).withNonRotatedSize(size));
          options = _options(tokens, fitted.center, fitted.zoom);
        }
        return FlutterMap(
          mapController: mapController,
          options: options,
          children: [
            TileLayer(
              urlTemplate: AppMapConfig.tileUrl,
              userAgentPackageName: AppMapConfig.userAgentPackageName,
              // Day sky: pale yellow land, dark blue roads. Night sky: navy land,
              // blue roads.
              tileBuilder: tokens.day ? dayTileBuilder : nightTileBuilder,
            ),
            ...children,
            SimpleAttributionWidget(source: const Text(AppMapConfig.attribution), backgroundColor: tokens.card),
          ],
        );
      },
    );
  }

  MapOptions _options(SkyTokens tokens, LatLng center, double zoom) => MapOptions(
        initialCenter: center,
        initialZoom: zoom,
        initialCameraFit: initialCameraFit,
        backgroundColor: tokens.day ? Sky.dayBg : Sky.bg,
        interactionOptions: InteractionOptions(flags: interactive ? AppMapConfig.interactionFlags : InteractiveFlag.none),
        onTap: onTap,
        onPositionChanged: onPositionChanged,
      );
}

/// Draws an OSM tile for Night sky: dark navy land, blue roads (brighter for
/// bigger roads), dim blue water and light blue labels.
///
/// The filter turns each pixel into its inverted brightness and tints it blue,
/// so OSM's colours (orange and pink roads, green parks) all become shades of
/// blue that match the app instead of the red roads a plain colour inversion
/// gives.
Widget nightTileBuilder(BuildContext context, Widget tileWidget, TileImage tile) =>
    ColorFiltered(colorFilter: nightTileFilter, child: tileWidget);

/// The colour filter [nightTileBuilder] puts on each tile:
/// `out = tint * (255 - luminance) + base`, with tint (0.55, 0.85, 1.25) and
/// base (8, 12, 20), so OSM's light background becomes #101927 and its
/// motorways #395883.
const ColorFilter nightTileFilter = ColorFilter.matrix(<double>[
  -0.1169, -0.3934, -0.0397, 0, 148.25, // R
  -0.1807, -0.6079, -0.0614, 0, 228.75, // G
  -0.2658, -0.8940, -0.0902, 0, 338.75, // B
  0, 0, 0, 1, 0, // A
]);

/// Draws an OSM tile for Day sky: the light twin of [nightTileBuilder]. Pale
/// yellow land with dark blue roads (darkest for the biggest roads).
Widget dayTileBuilder(BuildContext context, Widget tileWidget, TileImage tile) =>
    ColorFiltered(colorFilter: dayTileFilter, child: tileWidget);

/// The colour filter [dayTileBuilder] puts on each tile: a steep yellow-to-blue
/// ramp on each pixel's luminance, so OSM's light background becomes pale yellow
/// #FBF5DC, its motorways dark blue #1B408F, and anything darker (labels) near black.
const ColorFilter dayTileFilter = ColorFilter.matrix(<double>[
  0.6464, 2.1746, 0.2195, 0, -475.6892, // R
  0.5229, 1.7590, 0.1776, 0, -342.8108, // G
  0.2212, 0.7442, 0.0751, 0, -28.6892, // B
  0, 0, 0, 1, 0, // A
]);
