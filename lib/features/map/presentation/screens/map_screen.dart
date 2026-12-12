import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/themes/app_palette.dart';
import '../../../../core/themes/app_spacing.dart';
import '../../../../core/themes/app_text_styles.dart';
import '../../../../core/widgets/circle_icon_button.dart';
import '../../../../core/widgets/screen_header.dart';
import '../../../../core/widgets/state_views.dart';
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
    return Scaffold(
      body: BlocBuilder<MapCubit, MapState>(
        builder: (context, state) => switch (state.status) {
          MapStatus.loading => const _MessageView(child: AppLoader()),
          MapStatus.failure => _MessageView(
              child: ErrorState(
                message: state.error?.message ?? AppStrings.genericError,
                onRetry: context.read<MapCubit>().load,
              ),
            ),
          MapStatus.empty => const _MapView(places: []),
          MapStatus.loaded => _MapView(places: state.places),
        },
      ),
    );
  }
}

/// Header + one message (loading or error) on the plain background.
class _MessageView extends StatelessWidget {
  const _MessageView({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: [
          const _Header(),
          AppGap.h24,
          child,
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return ScreenHeader(
      title: 'Map',
      fallbackRoute: AppRoutes.places,
      trailing: CircleIconButton(
        icon: Icons.view_list_rounded,
        tooltip: 'Show as list',
        background: palette.card,
        foreground: palette.ink,
        onPressed: () => context.canPop() ? context.pop() : context.go(AppRoutes.places),
      ),
    );
  }
}

class _MapView extends StatelessWidget {
  const _MapView({required this.places});

  final List<MapPlace> places;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final points = [for (final place in places) LatLng(place.latitude, place.longitude)];

    return Stack(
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
            backgroundColor: palette.background,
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
              backgroundColor: palette.card.withValues(alpha: 0.85),
            ),
          ],
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: palette.background,
                borderRadius: BorderRadius.circular(AppRadii.pill),
                boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 10, offset: Offset(0, 2))],
              ),
              child: const _Header(),
            ),
          ),
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 40,
          child: SafeArea(
            top: false,
            child: places.isEmpty
                ? EmptyState(
                    icon: Icons.location_on_outlined,
                    title: 'No places yet',
                    message: 'Save the spots you love and the ones you still want to see. They will show up here.',
                    actionLabel: 'Add place',
                    onAction: () => _addPlace(context),
                  )
                : const Align(alignment: Alignment.bottomLeft, child: _Legend()),
          ),
        ),
      ],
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
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 8, offset: Offset(0, 2))],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final status in PlaceStatus.values) ...[
            if (status != PlaceStatus.values.first) AppGap.w12,
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(color: mapStatusColor(palette, status), shape: BoxShape.circle),
            ),
            AppGap.w6,
            Text(status.label, style: AppTextStyles.body(size: 12, weight: FontWeight.w700, color: palette.ink)),
          ],
        ],
      ),
    );
  }
}
