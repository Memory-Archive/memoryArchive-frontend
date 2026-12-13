import '../../../../core/networking/json_helpers.dart';
import '../../../../core/networking/paged.dart';
import '../../domain/entities/place_suggestion.dart';

/// Reads the `data` of `GET /ai/places/recommendations`.
///
/// The backend route isn't built yet, so this accepts a plain list,
/// `{ items: [...] }` or `{ recommendations: [...] }`. Each item:
/// ```json
/// { "name": "Ras Mohammed", "area": "South Sinai",
///   "reason": "You loved diving at Blue Hole",
///   "placeId": null, "provider": "google", "providerPlaceId": "ChIJ…",
///   "latitude": 27.73, "longitude": 34.25 }
/// ```
/// `address` / `vicinity` are accepted for the area, `why` / `explanation`
/// for the reason. Items without a name are skipped.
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
  );
}
