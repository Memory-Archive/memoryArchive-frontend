import 'package:flutter/material.dart';

import '../../../../core/themes/app_palette.dart';
import '../../../../core/themes/app_spacing.dart';
import '../../../../core/themes/app_text_styles.dart';
import '../../domain/entities/map_place.dart';
import 'map_place_marker.dart';

/// Opens the sheet for a tapped marker. Returns true if "View place" was
/// tapped.
Future<bool> showMapPlaceSheet(BuildContext context, MapPlace place) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    useSafeArea: true,
    backgroundColor: context.palette.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.sheet)),
    ),
    builder: (_) => _MapPlaceSheet(place: place),
  );
  return result ?? false;
}

class _MapPlaceSheet extends StatelessWidget {
  const _MapPlaceSheet({required this.place});

  final MapPlace place;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final count = place.memoryCount;
    final address = place.savedPlace.place.address;
    final statusColor = mapStatusColor(palette, place.status);

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: palette.line, borderRadius: BorderRadius.circular(AppRadii.pill)),
            ),
          ),
          AppGap.h16,
          Text(place.name, style: AppTextStyles.display(size: 24, color: palette.ink)),
          if (address != null) ...[
            AppGap.h4,
            Text(address, style: AppTextStyles.body(size: 14, color: palette.muted)),
          ],
          AppGap.h12,
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                  border: Border.all(color: statusColor.withValues(alpha: 0.4)),
                ),
                child: Text(
                  place.status.label,
                  style: AppTextStyles.body(size: 12, weight: FontWeight.w700, color: statusColor),
                ),
              ),
              AppGap.w12,
              Icon(Icons.photo_library_outlined, size: 18, color: palette.muted),
              AppGap.w6,
              Text(
                count == 0 ? 'No memories yet' : '$count ${count == 1 ? 'memory' : 'memories'}',
                style: AppTextStyles.body(size: 14, color: palette.muted),
              ),
            ],
          ),
          AppGap.h20,
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => Navigator.of(context).pop(true),
              icon: const Icon(Icons.arrow_forward_rounded, size: 18),
              label: const Text('View place'),
              style: FilledButton.styleFrom(
                backgroundColor: palette.accent,
                foregroundColor: palette.onAccent,
                shape: const StadiumBorder(),
                minimumSize: const Size(0, AppSizes.button),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
