import '../../../../core/networking/json_helpers.dart';
import '../../../../core/networking/paged.dart';
import '../../domain/entities/place_suggestion.dart';

/// Reads the `data` of `GET /recommendations`:
/// ```json
/// { "items": [{ "place": { "id", "name", "address", "latitude", "longitude",
///                          "provider", "providerPlaceId" },
///               "reason": "Because you visited Dahab", "score": 0.91,
///               "distanceKm": 22.4 }] }
/// ```
/// A plain list, flat items (`name`, `area`, ...) and `{ recommendations }`
/// are accepted too. `address` / `vicinity` are read as the area, `why` /
/// `explanation` as the reason. Items without a name are skipped.
List<PlaceSuggestion> parsePlaceSuggestions(Object? data) {
  Object? list = data;
  if (data is Map) {
    list = data['items'] ?? data['recommendations'] ?? data['places'];
  }
  final items = asJsonList(list, 'recommendations');
  final result = <PlaceSuggestion>[];
  for (final item in items) {
    if (item is! Map) continue;
    final suggestion = parsePlaceSuggestionJson(asJsonMap(item, 'recommendation'));
    if (suggestion != null) result.add(suggestion);
  }
  return result;
}

PlaceSuggestion? parsePlaceSuggestionJson(Map<String, dynamic> json) {
  var placeJson = const <String, dynamic>{};
  final nested = json['place'];
  if (nested is Map) placeJson = asJsonMap(nested, 'recommendation.place');

  String? read(List<String> keys) => readString(json, keys) ?? readString(placeJson, keys);

  final name = read(const ['name'])?.trim();
  if (name == null || name.isEmpty) return null;
  final providerPlaceId = read(const ['providerPlaceId', 'provider_place_id']);
  final placeId = readString(json, const ['placeId', 'place_id']) ?? (nested is Map ? readString(placeJson, const ['id']) : null);
  final id = providerPlaceId ?? placeId ?? readString(json, const ['id']) ?? name;
  return PlaceSuggestion(
    id: id,
    name: name,
    area: read(const ['area', 'address', 'vicinity', 'city']),
    reason: readString(json, const ['reason', 'why', 'explanation'])?.trim() ?? 'Picked for you',
    placeId: placeId,
    provider: read(const ['provider']),
    providerPlaceId: providerPlaceId,
    latitude: readDouble(json, const ['latitude', 'lat']) ?? readDouble(placeJson, const ['latitude', 'lat']),
    longitude: readDouble(json, const ['longitude', 'lng']) ?? readDouble(placeJson, const ['longitude', 'lng']),
    score: readDouble(json, const ['score']),
    distanceKm: readDouble(json, const ['distanceKm', 'distance_km']),
  );
}
