import 'package:flutter/material.dart';

import '../../../../core/themes/app_palette.dart';
import '../../../../core/themes/app_spacing.dart';
import '../../../../core/themes/app_text_styles.dart';
import '../../../places/domain/entities/place.dart';
import '../../domain/entities/map_place.dart';

/// Size of the marker's touch area (the pin itself is smaller).
const double mapMarkerSize = AppSizes.touch + 8;

/// Colour of a place's pin: the accent for Visited, muted for Want to visit.
Color mapStatusColor(AppPalette palette, PlaceStatus status) =>
    status == PlaceStatus.visited ? palette.accent : palette.muted;

/// Round pin with a status icon and, when the place has memories, a count
/// badge in the corner.
class MapPlaceMarker extends StatelessWidget {
  const MapPlaceMarker({super.key, required this.place, required this.onTap});

  final MapPlace place;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final visited = place.status == PlaceStatus.visited;
    final count = place.memoryCount;
    final label = '${place.name}, ${place.status.label}'
        '${count > 0 ? ', $count ${count == 1 ? 'memory' : 'memories'}' : ''}';

    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: mapStatusColor(palette, place.status),
                shape: BoxShape.circle,
                border: Border.all(color: palette.card, width: 3),
                boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 6, offset: Offset(0, 2))],
              ),
              child: Icon(
                visited ? Icons.check_rounded : Icons.flag_rounded,
                size: 18,
                color: palette.card,
              ),
            ),
            if (count > 0)
              Positioned(
                top: 2,
                right: 2,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: palette.ink,
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                    border: Border.all(color: palette.card, width: 2),
                  ),
                  child: Text(
                    count > 99 ? '99+' : '$count',
                    style: AppTextStyles.body(size: 10, weight: FontWeight.w700, color: palette.background),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
