import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../sky/sky_theme.dart';
import 'app_map_config.dart';

/// The app's map: OpenStreetMap tiles (navy with pale yellow roads in Night sky,
/// pale blue with pale yellow roads in Day sky),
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
              // Day sky: pale blue land, pale yellow roads. Night sky: navy land,
              // pale yellow roads.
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

/// Draws an OSM tile for Night sky: dark navy land, pale yellow roads
/// (brightest for the biggest roads) and light labels.
Widget nightTileBuilder(BuildContext context, Widget tileWidget, TileImage tile) =>
    ColorFiltered(colorFilter: nightTileFilter, child: tileWidget);

/// The colour filter [nightTileBuilder] puts on each tile, fitted so OSM's
/// light background becomes navy #161F28, its orange and pink roads pale
/// yellow (#A89557 to #D1B96C), and its black labels near-white #F1F8FA.
const ColorFilter nightTileFilter = ColorFilter.matrix(<double>[
  1.5112, -0.9253, -1.5589, 0, 241.4685, // R
  1.1087, -0.7913, -1.2747, 0, 248.8772, // G
  0.0803, -0.4825, -0.4883, 0, 250.3789, // B
  0, 0, 0, 1, 0, // A
]);

/// Draws an OSM tile for Day sky: the light twin of [nightTileBuilder]. Pale
/// blue land, pale yellow roads and navy labels.
Widget dayTileBuilder(BuildContext context, Widget tileWidget, TileImage tile) =>
    ColorFiltered(colorFilter: dayTileFilter, child: tileWidget);

/// The colour filter [dayTileBuilder] puts on each tile, fitted so OSM's light
/// background becomes pale blue #EAF0F3, its orange and pink roads pale
/// yellow (#DFC97C to #FFEA98), and its black labels navy #103A7D.
const ColorFilter dayTileFilter = ColorFilter.matrix(<double>[
  0.9529, 0.2300, -0.2888, 0, 16.0017, // R
  0.3803, 0.3702, 0.0050, 0, 58.5607, // G
  -1.0775, 0.6913, 0.9148, 0, 125.8297, // B
  0, 0, 0, 1, 0, // A
]);
