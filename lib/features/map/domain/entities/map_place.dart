import '../../../places/domain/entities/place.dart';

/// One marker on the map: a saved place plus the memories made there.
///
/// Memories are matched by `memories.placeId == saved place's place.id`, so
/// all memories at one place share one marker.
class MapPlace {
  const MapPlace({required this.savedPlace, this.memoryCount = 0});

  final SavedPlace savedPlace;
  final int memoryCount;

  String get name => savedPlace.name;
  PlaceStatus get status => savedPlace.status;
  double get latitude => savedPlace.place.latitude;
  double get longitude => savedPlace.place.longitude;
}
