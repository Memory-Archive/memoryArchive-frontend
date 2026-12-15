import '../../../../core/networking/json_helpers.dart';
import '../../../../core/networking/paged.dart';
import '../../domain/entities/place.dart';

/// `places` row: `id, name, address, latitude, longitude, provider,
/// providerPlaceId, createdAt`.
Place parsePlaceJson(Map<String, dynamic> json) {
  final lat = readDouble(json, const ['latitude', 'lat']);
  final lng = readDouble(json, const ['longitude', 'lng']);
  if (lat == null || lng == null) throw DtoParsingException('Place: missing latitude/longitude');
  return Place(
    id: readRequiredString(json, const ['id'], 'Place'),
    name: readRequiredString(json, const ['name'], 'Place'),
    address: readString(json, const ['address']),
    latitude: lat,
    longitude: lng,
  );
}

/// `saved_places` row with its `place`: `id, placeId, notes, targetDate,
/// status, isFavourite, area, coverUrl, createdAt, updatedAt, place {...}`.
/// `coverUrl` is null until a cover photo is uploaded.
SavedPlace parseSavedPlaceJson(Map<String, dynamic> json) {
  final placeJson = json['place'];
  if (placeJson is! Map) throw DtoParsingException('SavedPlace: missing "place"');
  return SavedPlace(
    id: readRequiredString(json, const ['id'], 'SavedPlace'),
    place: parsePlaceJson(asJsonMap(placeJson, 'SavedPlace.place')),
    status: PlaceStatus.fromApi(readString(json, const ['status'])),
    notes: readString(json, const ['notes']),
    targetDate: readDate(json, const ['targetDate', 'target_date']),
    isFavourite: readBool(json, const ['isFavourite', 'is_favourite']),
    createdAt: readDate(json, const ['createdAt', 'created_at']),
    coverUrl: _nonEmpty(readString(json, const ['coverUrl', 'cover_url'])),
  );
}

String? _nonEmpty(String? value) {
  final trimmed = value?.trim();
  return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
}

Paged<SavedPlace> parseSavedPlacePage(Object? data) =>
    parsePaged(data, parseSavedPlaceJson, 'savedPlaces');

SavedPlace parseSavedPlace(Object? data) =>
    parseSavedPlaceJson(unwrapObject(data, 'savedPlace', 'savedPlace'));

Place parsePlace(Object? data) => parsePlaceJson(unwrapObject(data, 'place', 'place'));
