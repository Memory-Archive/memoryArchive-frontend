import 'package:flutter/material.dart';

import '../../../../core/sky/sky_theme.dart';
import '../../../../core/sky/sky_widgets.dart';
import '../../../places/domain/entities/place.dart';
import '../../domain/entities/map_place.dart';

/// Opens the glass sheet for a tapped marker. Returns true if "View place"
/// was tapped.
Future<bool> showMapPlaceSheet(BuildContext context, MapPlace place) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    elevation: 0,
    barrierColor: const Color(0x80060914),
    builder: (_) => _MapPlaceSheet(place: place),
  );
  return result ?? false;
}

class _MapPlaceSheet extends StatelessWidget {
  const _MapPlaceSheet({required this.place});

  final MapPlace place;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    final count = place.memoryCount;
    final address = place.savedPlace.place.address;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: GlassCard(
        color: tokens.day ? const Color(0xF2FFFFFF) : const Color(0xF20D161E),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: tokens.cardBorder, borderRadius: BorderRadius.circular(999)),
              ),
            ),
            const SizedBox(height: 16),
            Text(place.name, style: Sky.heading(size: 28, color: tokens.fg)),
            if (address != null) ...[
              const SizedBox(height: 6),
              Text(address, style: Sky.body2(size: 14, color: tokens.muted)),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                SkyChip(place.status.label, highlight: place.status == PlaceStatus.visited),
                const SizedBox(width: 12),
                Text('✧', style: Sky.body2(size: 14, color: tokens.accent)),
                const SizedBox(width: 6),
                Text(
                  count == 0 ? 'No memories yet' : '$count ${count == 1 ? 'memory' : 'memories'}',
                  style: Sky.body2(size: 14, color: tokens.muted),
                ),
              ],
            ),
            const SizedBox(height: 20),
            SkyButton(label: 'View place →', onPressed: () => Navigator.of(context).pop(true)),
          ],
        ),
      ),
    );
  }
}
