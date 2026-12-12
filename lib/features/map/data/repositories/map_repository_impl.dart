import '../../../../core/networking/api_result.dart';
import '../../../../core/networking/paged.dart';
import '../../../memories/domain/repositories/memories_repository.dart';
import '../../../places/domain/entities/place.dart';
import '../../../places/domain/repositories/places_repository.dart';
import '../../domain/entities/map_place.dart';
import '../../domain/repositories/map_repository.dart';

/// Builds the map from the places and memories repositories, so it goes
/// through the same Dio client (and mock data sources) as the rest of the
/// app.
class MapRepositoryImpl implements MapRepository {
  MapRepositoryImpl(this._places, this._memories);

  final PlacesRepository _places;
  final MemoriesRepository _memories;

  static const int _pageSize = 100;

  /// Safety stop, so a bad `meta` can't loop forever (50 × 100 items).
  static const int _maxPages = 50;

  @override
  Future<ApiResult<List<MapPlace>>> getMapPlaces() async {
    final saved = await _loadAll<SavedPlace>((page) => _places.getSavedPlaces(page: page, limit: _pageSize));
    final List<SavedPlace> places;
    switch (saved) {
      case ApiSuccess(:final data):
        places = data;
      case ApiFailure(:final error):
        return ApiFailure(error);
    }
    if (places.isEmpty) return const ApiSuccess([]);

    // Memories only add the count badge: if they fail (or the route isn't
    // ready yet), the places still show, without counts.
    final counts = <String, int>{};
    final memories = await _loadAll((page) => _memories.getPage(page: page, limit: _pageSize));
    if (memories case ApiSuccess(:final data)) {
      for (final memory in data) {
        final placeId = memory.placeId;
        if (placeId != null) counts[placeId] = (counts[placeId] ?? 0) + 1;
      }
    }

    return ApiSuccess([
      for (final place in places) MapPlace(savedPlace: place, memoryCount: counts[place.place.id] ?? 0),
    ]);
  }

  /// Fetches page 1, 2, 3... until the last page.
  Future<ApiResult<List<T>>> _loadAll<T>(Future<ApiResult<Paged<T>>> Function(int page) fetch) async {
    final items = <T>[];
    for (var page = 1; page <= _maxPages; page++) {
      final result = await fetch(page);
      switch (result) {
        case ApiSuccess(:final data):
          items.addAll(data.items);
          if (!data.hasMore || data.items.isEmpty) return ApiSuccess(items);
        case ApiFailure(:final error):
          return ApiFailure<List<T>>(error);
      }
    }
    return ApiSuccess(items);
  }
}
