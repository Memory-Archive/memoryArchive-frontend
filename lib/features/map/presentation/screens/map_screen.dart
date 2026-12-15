import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/sky/sky_page.dart';
import '../../../../core/sky/sky_theme.dart';
import '../../../../core/sky/sky_widgets.dart';
import '../../../places/domain/entities/place.dart';
import '../../domain/entities/map_place.dart';
import '../cubit/map_cubit.dart';
import '../widgets/map_place_marker.dart';
import '../widgets/map_place_sheet.dart';

/// OpenStreetMap tiles (free, no key). OSM's tile policy asks for a real
/// User-Agent, which flutter_map builds from this package name.
const String _tileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
const String _userAgentPackageName = 'com.dawenha.app';

/// Where the map opens when there are no places: Egypt.
const LatLng _defaultCenter = LatLng(26.8, 30.8);
const double _defaultZoom = 5;

/// Map of my places. Needs a [MapCubit] above it (see the router).
class MapScreen extends StatelessWidget {
  const MapScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MapCubit, MapState>(
      builder: (context, state) => switch (state.status) {
        MapStatus.loading => const _MessageView(child: SkyLoader()),
        MapStatus.failure => _MessageView(
            child: SkyMessage(
              title: "The map didn't load",
              message: state.error?.message ?? AppStrings.genericError,
              action: 'Try again',
              onAction: context.read<MapCubit>().load,
            ),
          ),
        MapStatus.empty => const _MapView(places: []),
        MapStatus.loaded => _MapView(places: state.places),
      },
    );
  }
}

/// Top bar + one message (loading or error) on the living sky.
class _MessageView extends StatelessWidget {
  const _MessageView({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SkyPage(
      child: Column(
        children: [
          const _TopBar(),
          Expanded(
            child: Center(
              child: Padding(padding: const EdgeInsets.symmetric(horizontal: 22), child: child),
            ),
          ),
        ],
      ),
    );
  }
}

/// Back, the "Map" title, and "Show as list" (back to the Places carousel).
class _TopBar extends StatelessWidget {
  const _TopBar();

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return SkyTopBar(
      fallbackRoute: AppRoutes.places,
      center: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: tokens.day ? const Color(0xCCFFFFFF) : const Color(0xB3060914),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: tokens.cardBorder),
          ),
          child: const SkyHeading(before: 'Your ', accent: 'map', size: 22),
        ),
      ),
      actions: [
        GhostButton.round(
          symbol: '☰',
          tooltip: 'Show as list',
          onPressed: () => context.canPop() ? context.pop() : context.go(AppRoutes.places),
        ),
      ],
    );
  }
}

class _MapView extends StatelessWidget {
  const _MapView({required this.places});

  final List<MapPlace> places;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    final points = [for (final place in places) LatLng(place.latitude, place.longitude)];

    return Scaffold(
      backgroundColor: tokens.day ? Sky.dayBg : Sky.bg,
      body: Stack(
        children: [
          FlutterMap(
            // A new list (after a reload) builds a new map, so the camera fits
            // the new markers.
            key: ObjectKey(places),
            options: MapOptions(
              initialCenter: _defaultCenter,
              initialZoom: _defaultZoom,
              initialCameraFit: points.isEmpty
                  ? null
                  : CameraFit.coordinates(
                      coordinates: points,
                      padding: const EdgeInsets.fromLTRB(48, 140, 48, 120),
                      maxZoom: 14,
                    ),
              backgroundColor: tokens.day ? Sky.dayBg : Sky.bg,
              interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
            ),
            children: [
              TileLayer(urlTemplate: _tileUrl, userAgentPackageName: _userAgentPackageName),
              MarkerLayer(
                markers: [
                  for (final place in places)
                    Marker(
                      point: LatLng(place.latitude, place.longitude),
                      width: mapMarkerSize,
                      height: mapMarkerSize,
                      child: MapPlaceMarker(place: place, onTap: () => _openPlace(context, place)),
                    ),
                ],
              ),
              SimpleAttributionWidget(
                source: const Text('OpenStreetMap contributors'),
                backgroundColor: tokens.card,
              ),
            ],
          ),
          const SafeArea(bottom: false, child: _TopBar()),
          Positioned(
            left: 22,
            right: 22,
            bottom: 40,
            child: SafeArea(
              top: false,
              child: places.isEmpty
                  ? SkyMessage(
                      title: 'No places yet',
                      message: 'Save the spots you love and the ones you still want to see. They will show up here.',
                      action: 'Add a place',
                      onAction: () => _addPlace(context),
                    )
                  : const Align(alignment: Alignment.bottomLeft, child: _Legend()),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openPlace(BuildContext context, MapPlace place) async {
    final open = await showMapPlaceSheet(context, place);
    if (!open || !context.mounted) return;
    await context.push(AppRoutes.placeDetailsPath(place.savedPlace.id));
    // The place may have been edited or removed.
    if (context.mounted) context.read<MapCubit>().load();
  }

  Future<void> _addPlace(BuildContext context) async {
    final added = await context.push<bool>(AppRoutes.addPlace);
    if (added == true && context.mounted) context.read<MapCubit>().load();
  }
}

/// Which colour is which status.
class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return GlassCard(
      radius: 999,
      color: tokens.day ? const Color(0xE6FFFFFF) : const Color(0xE60D161E),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final status in PlaceStatus.values) ...[
            if (status != PlaceStatus.values.first) const SizedBox(width: 12),
            Text(
              status == PlaceStatus.visited ? '✦' : '✧',
              style: Sky.body2(size: 14, weight: FontWeight.w700, color: mapStatusColor(tokens, status)),
            ),
            const SizedBox(width: 6),
            Text(status.label, style: Sky.body2(size: 12, weight: FontWeight.w700, color: tokens.fg)),
          ],
        ],
      ),
    );
  }
}
