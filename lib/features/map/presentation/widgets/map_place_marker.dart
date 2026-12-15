import 'package:flutter/material.dart';

import '../../../../core/sky/sky_theme.dart';
import '../../../places/domain/entities/place.dart';
import '../../domain/entities/map_place.dart';

/// Size of the marker's touch area (the pin itself is smaller).
const double mapMarkerSize = 56;

/// Colour of a place's pin: the accent for Visited, muted for Want to visit
/// (a dim seed star, as on the Places carousel).
Color mapStatusColor(SkyTokens tokens, PlaceStatus status) =>
    status == PlaceStatus.visited ? tokens.accent : tokens.muted;

/// Round glowing star pin and, when the place has memories, a count badge in
/// the corner.
class MapPlaceMarker extends StatelessWidget {
  const MapPlaceMarker({super.key, required this.place, required this.onTap});

  final MapPlace place;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    final visited = place.status == PlaceStatus.visited;
    final color = mapStatusColor(tokens, place.status);
    final pinFill = tokens.day ? Colors.white : Sky.bg;
    final count = place.memoryCount;
    final label = '${place.name}, ${place.status.label}'
        '${count > 0 ? ', $count ${count == 1 ? 'memory' : 'memories'}' : ''}';

    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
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
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: pinFill,
                shape: BoxShape.circle,
                border: Border.all(color: color, width: 2),
                boxShadow: [BoxShadow(color: color.withValues(alpha: visited ? .55 : .25), blurRadius: visited ? 16 : 8)],
              ),
              child: Text(visited ? '✦' : '✧', style: Sky.body2(size: 18, weight: FontWeight.w700, color: color, height: 1)),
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
                    color: Sky.mint,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: pinFill, width: 2),
                  ),
                  child: Text(
                    count > 99 ? '99+' : '$count',
                    style: Sky.body2(size: 10, weight: FontWeight.w700, color: Sky.onMint, height: 1),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
