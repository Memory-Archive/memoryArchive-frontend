import '../../../memories/domain/entities/memory.dart';

/// One photo from a memory, with the memory's date (DAW-53).
class MemoryPhoto {
  const MemoryPhoto({required this.url, required this.date, required this.memoryId, required this.memoryTitle});

  /// A photo URL from the backend (`media[].secureUrl`), or an asset path
  /// in mock mode.
  final String url;

  /// The memory's `memory_date`: the day the photo is from.
  final DateTime date;
  final String memoryId;
  final String memoryTitle;

  /// Every photo of [memories], oldest first. A memory without a `photos`
  /// list still gives its cover.
  static List<MemoryPhoto> fromMemories(Iterable<Memory> memories) {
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

/// A Then & Now made by the app, like "On this day" in a gallery: the
/// oldest and the newest photo from the memories at one place.
///
/// It only exists when the place has at least two memories with photos
/// from different days: one memory alone (even with many photos) never
/// makes a Then & Now. Nobody picks photos by hand.
class ThenNowPair {
  const ThenNowPair({required this.placeId, required this.then, required this.now});

  /// The place's id (`places.id`, the memories' `placeId`).
  final String? placeId;
  final MemoryPhoto then;
  final MemoryPhoto now;

  Duration get gap => now.date.difference(then.date);

  /// The pair for the memories at one place, or null when there's nothing
  /// to compare: fewer than two memories with photos, or all on one day.
  static ThenNowPair? find(Iterable<Memory> memories, {String? placeId}) {
    final photos = MemoryPhoto.fromMemories(memories);
    if (photos.length < 2) return null;
    final then = photos.first, now = photos.last;
    if (then.memoryId == now.memoryId || !_day(now.date).isAfter(_day(then.date))) return null;
    return ThenNowPair(placeId: placeId, then: then, now: now);
  }

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  /// One pair per place found in [memories], the biggest gap first.
  static List<ThenNowPair> forPlaces(Iterable<Memory> memories) {
    final byPlace = <String, List<Memory>>{};
    for (final m in memories) {
      final id = m.placeId;
      if (id != null) (byPlace[id] ??= []).add(m);
    }
    final pairs = [
      for (final entry in byPlace.entries)
        if (find(entry.value, placeId: entry.key) case final pair?) pair,
    ]..sort((a, b) => b.gap.compareTo(a.gap));
    return pairs;
  }

  /// The pair to show today: changes each day when several places have one,
  /// like a gallery's daily memory.
  static ThenNowPair? ofTheDay(List<ThenNowPair> pairs, DateTime today) {
    if (pairs.isEmpty) return null;
    final day = DateTime.utc(today.year, today.month, today.day).difference(DateTime.utc(today.year)).inDays;
    return pairs[day % pairs.length];
  }
}
