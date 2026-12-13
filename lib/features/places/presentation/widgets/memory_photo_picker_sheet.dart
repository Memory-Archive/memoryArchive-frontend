import 'package:flutter/material.dart';

import '../../../../core/helpers/date_format.dart';
import '../../../../core/sky/sky_theme.dart';
import '../../../../core/sky/sky_widgets.dart';
import '../../../../core/widgets/app_image.dart';
import '../../../memories/domain/entities/memory.dart';

/// One photo from a memory, with the memory's date (DAW-53).
class MemoryPhoto {
  const MemoryPhoto({required this.url, required this.date, required this.memoryId, required this.memoryTitle});

  /// A photo URL from the backend (`media[].url`, DAW-34), or an asset path
  /// in mock mode.
  final String url;

  /// The memory's `memory_date`: the day the photo is from.
  final DateTime date;
  final String memoryId;
  final String memoryTitle;

  /// Every photo of [memories], oldest first. A memory without a `photos`
  /// list still gives its cover.
  static List<MemoryPhoto> fromMemories(List<Memory> memories) {
    final photos = <MemoryPhoto>[];
    for (final m in memories) {
      final urls = m.photos.isNotEmpty ? m.photos : [if (m.coverImage != null && m.coverImage!.isNotEmpty) m.coverImage!];
      for (final url in urls.toSet()) {
        photos.add(MemoryPhoto(url: url, date: m.memoryDate, memoryId: m.id, memoryTitle: m.title));
      }
    }
    photos.sort((a, b) => a.date.compareTo(b.date));
    return photos;
  }

  @override
  bool operator ==(Object other) => other is MemoryPhoto && other.url == url && other.memoryId == memoryId;

  @override
  int get hashCode => Object.hash(url, memoryId);
}

/// Bottom sheet with the photos from the memories at a place. Returns the
/// chosen [MemoryPhoto], or null if closed.
Future<MemoryPhoto?> showMemoryPhotoPicker(
  BuildContext context, {
  required String title,
  required List<MemoryPhoto> photos,
  MemoryPhoto? selected,
}) =>
    showModalBottomSheet<MemoryPhoto>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.75,
        child: _MemoryPhotoPicker(title: title, photos: photos, selected: selected),
      ),
    );

class _MemoryPhotoPicker extends StatelessWidget {
  const _MemoryPhotoPicker({required this.title, required this.photos, this.selected});

  final String title;
  final List<MemoryPhoto> photos;
  final MemoryPhoto? selected;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Sky.heading(size: 26, color: tokens.fg)),
          const SizedBox(height: 4),
          Text('Photos from your memories here.', style: Sky.body2(size: 14, color: tokens.muted)),
          const SizedBox(height: 14),
          Expanded(
            child: GridView.builder(
              itemCount: photos.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: .8,
              ),
              itemBuilder: (context, index) {
                final photo = photos[index];
                final isSelected = photo == selected;
                return Semantics(
                  button: true,
                  selected: isSelected,
                  label: '${photo.memoryTitle}, ${AppDateFormat.monthYear(photo.date)}',
                  child: GestureDetector(
                    onTap: () => Navigator.of(context).pop(photo),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          AppImage(photo.url),
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: Container(
                              padding: const EdgeInsets.fromLTRB(8, 14, 8, 6),
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [Color(0x00000000), Color(0xB3000000)],
                                ),
                              ),
                              child: Text(
                                AppDateFormat.shortMonthYear(photo.date).toUpperCase(),
                                style: Sky.label(color: Colors.white),
                              ),
                            ),
                          ),
                          if (isSelected)
                            DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: tokens.accent, width: 3),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
