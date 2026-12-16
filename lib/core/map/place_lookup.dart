import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:latlong2/latlong.dart';

import '../constants/api_endpoints.dart';
import '../networking/json_helpers.dart';
import '../networking/paged.dart';
import 'app_map_config.dart';

/// A place found on the map by name or under the pin.
class FoundPlace {
  const FoundPlace({
    required this.name,
    required this.point,
    this.area,
    this.providerPlaceId,
    this.placeId,
  });

  /// "Wadi El Rayan"
  final String name;

  /// "Faiyum, Egypt"
  final String? area;
  final LatLng point;

  /// The OpenStreetMap object, e.g. "W123456" (way 123456). Sent to
  /// `POST /places` as `provider: osm` so the backend reuses the same place
  /// when someone else adds it.
  final String? providerPlaceId;

  /// Set when the place is already in our database (`places.id`): the
  /// app saves that place instead of creating another.
  final String? placeId;

  static const String provider = 'osm';

  /// Kilometres from [from] (great-circle).
  double distanceKm(LatLng from) => const Distance().as(LengthUnit.Kilometer, from, point);
}

/// Finds places by name and names the spot under the pin.
abstract interface class PlaceLookup {
  /// Places whose name matches [query], nearest to [near] first.
  Future<List<FoundPlace>> search(String query, {required LatLng near, int limit = 8});

  /// The place at [point], or null when there's nothing named there (open
  /// desert, the sea).
  Future<FoundPlace?> reverse(LatLng point);
}

/// The backend's `GET /places/lookup` and `GET /places/reverse`
/// (Photon/OpenStreetMap behind a cache and a rate limit, plus places
/// already saved in our database).
///
/// Until a backend has those routes (a 400 or 404 from `/places/:placeId`),
/// it asks [fallback] instead.
class BackendPlaceLookup implements PlaceLookup {
  BackendPlaceLookup(this._dio, {required this.fallback});

  final Dio _dio;
  final PlaceLookup fallback;
  bool _useFallback = false;

  @override
  Future<List<FoundPlace>> search(String query, {required LatLng near, int limit = 8}) => _orFallback(
        () async {
          final response = await _dio.get<dynamic>(ApiEndpoints.placesLookup, queryParameters: {
            'q': query.trim(),
            'lat': near.latitude,
            'lng': near.longitude,
            'limit': limit,
            'lang': 'en',
          });
          return parseLookup(unwrapData(response.data));
        },
        () => fallback.search(query, near: near, limit: limit),
      );

  @override
  Future<FoundPlace?> reverse(LatLng point) => _orFallback(
        () async {
          final response = await _dio.get<dynamic>(ApiEndpoints.placesReverse, queryParameters: {
            'lat': point.latitude,
            'lng': point.longitude,
            'lang': 'en',
          });
          return parseReverse(unwrapData(response.data));
        },
        () => fallback.reverse(point),
      );

  Future<T> _orFallback<T>(Future<T> Function() backend, Future<T> Function() other) async {
    if (_useFallback) return other();
    try {
      return await backend();
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      if (status == 400 || status == 404 || status == 405 || status == 501) {
        _useFallback = true;
        return other();
      }
      rethrow;
    }
  }
}

/// `GET /places/lookup`: `saved` (already in our database) first, then
/// `external` (OpenStreetMap, not saved yet), as the backend ordered them.
List<FoundPlace> parseLookup(Object? data) {
  if (data is! Map) return [];
  return [
    for (final key in ['saved', 'external'])
      if (data[key] is List)
        for (final item in (data[key] as List).whereType<Map>())
          ?_fromBackend(Map<String, dynamic>.from(item), saved: key == 'saved'),
  ];
}

/// `GET /places/reverse`: the `suggestion` for the pin, or null.
FoundPlace? parseReverse(Object? data) {
  if (data is! Map || data['suggestion'] is! Map) return null;
  final suggestion = Map<String, dynamic>.from(data['suggestion'] as Map);
  return _fromBackend(suggestion, saved: false, placeIdKey: 'placeId');
}

FoundPlace? _fromBackend(Map<String, dynamic> json, {required bool saved, String placeIdKey = 'id'}) {
  final name = readString(json, ['name']);
  final lat = readDouble(json, ['latitude']);
  final lng = readDouble(json, ['longitude']);
  if (name == null || lat == null || lng == null) return null;
  final provider = readString(json, ['provider']);
  return FoundPlace(
    name: name,
    area: readString(json, ['address']),
    point: LatLng(lat, lng),
    providerPlaceId: provider == FoundPlace.provider ? readString(json, ['providerPlaceId']) : null,
    placeId: saved || placeIdKey != 'id' ? readString(json, [placeIdKey]) : null,
  );
}

/// Photon (photon.komoot.io): free OpenStreetMap search made for typing
/// ahead. (Nominatim's rules forbid search-as-you-type.) Used only while the
/// backend lacks `/places/lookup`; the app waits until typing or the map
/// stops before asking.
class PhotonPlaceLookup implements PlaceLookup {
  PhotonPlaceLookup({Dio? dio})
      : _dio = dio ??
            Dio(BaseOptions(
              baseUrl: 'https://photon.komoot.io',
              connectTimeout: const Duration(seconds: 8),
              receiveTimeout: const Duration(seconds: 8),
            ));

  final Dio _dio;

  @override
  Future<List<FoundPlace>> search(String query, {required LatLng near, int limit = 8}) async {
    final response = await _dio.get<dynamic>('/api/', queryParameters: {
      'q': query.trim(),
      'limit': limit,
      'lang': 'en',
      'lat': near.latitude,
      'lon': near.longitude,
    });
    final places = parsePhoton(response.data);
    places.sort((a, b) => a.distanceKm(near).compareTo(b.distanceKm(near)));
    return places;
  }

  @override
  Future<FoundPlace?> reverse(LatLng point) async {
    final response = await _dio.get<dynamic>('/reverse', queryParameters: {
      'lat': point.latitude,
      'lon': point.longitude,
      'lang': 'en',
      'limit': 1,
      // Look up to 2 km around, so a pin in open desert still finds the
      // visitor centre or village nearby.
      'radius': 2,
    });
    final places = parsePhoton(response.data);
    if (places.isEmpty) return null;
    // Name the spot under the pin, not the point Photon found nearby.
    final found = places.first;
    return FoundPlace(name: found.name, area: found.area, point: point, providerPlaceId: found.providerPlaceId);
  }
}

/// Reads Photon's GeoJSON answer. Features without any usable name are skipped.
List<FoundPlace> parsePhoton(Object? data) {
  final features = data is Map ? data['features'] : null;
  if (features is! List) return [];
  final seen = <String>{};
  final places = <FoundPlace>[];
  for (final feature in features.whereType<Map>()) {
    final props = feature['properties'];
    final coords = (feature['geometry'] as Map?)?['coordinates'];
    if (props is! Map || coords is! List || coords.length < 2) continue;
    String? text(String key) {
      final value = props[key]?.toString().trim();
      return (value == null || value.isEmpty) ? null : value;
    }

    final street = text('street');
    final name = text('name') ??
        (street == null ? null : [text('housenumber'), street].whereType<String>().join(' ')) ??
        text('district') ??
        text('locality') ??
        text('city') ??
        text('county') ??
        text('state');
    if (name == null) continue;
    final area = <String>[];
    for (final part in [text('city') ?? text('county'), text('state'), text('country')]) {
      if (part != null && part != name && !area.contains(part) && area.length < 2) area.add(part);
    }
    final osmType = text('osm_type');
    final osmId = text('osm_id');
    final id = osmType != null && osmId != null ? '$osmType$osmId' : null;
    if (id != null && !seen.add(id)) continue;
    places.add(FoundPlace(
      name: name,
      area: area.isEmpty ? null : area.join(', '),
      point: LatLng((coords[1] as num).toDouble(), (coords[0] as num).toDouble()),
      providerPlaceId: id,
    ));
  }
  return places;
}

/// Offline lookup for `USE_MOCK=true` and tests.
class MockPlaceLookup implements PlaceLookup {
  MockPlaceLookup({this.delay = const Duration(milliseconds: 250)});

  final Duration delay;

  static const List<FoundPlace> places = [
    FoundPlace(name: 'Wadi El Rayan', area: 'Faiyum, Egypt', point: LatLng(29.2069, 30.4199), providerPlaceId: 'R1001'),
    FoundPlace(name: 'Wadi el Natrun', area: 'Beheira, Egypt', point: LatLng(30.4167, 30.3333), providerPlaceId: 'N1002'),
    FoundPlace(name: 'Wadi Al-Hitan', area: 'Valley of the Whales, Faiyum', point: LatLng(29.2708, 30.0436), providerPlaceId: 'W1003'),
    FoundPlace(name: 'Wadi Rum', area: 'Aqaba, Jordan', point: LatLng(29.5765, 35.4195), providerPlaceId: 'R1004'),
    FoundPlace(name: 'Wadi Degla', area: 'Maadi, Cairo', point: LatLng(29.9516, 31.3125), providerPlaceId: 'W1005'),
    FoundPlace(name: 'Ras Mohammed', area: 'South Sinai, Egypt', point: LatLng(27.7314, 34.2547), providerPlaceId: 'R1006'),
    FoundPlace(name: 'Al-Azhar Park', area: 'Cairo, Egypt', point: LatLng(30.0406, 31.2643), providerPlaceId: 'W1007'),
    FoundPlace(name: 'Zamalek', area: 'Cairo, Egypt', point: LatLng(30.0609, 31.2197), providerPlaceId: 'R1008'),
    FoundPlace(name: 'Citadel of Qaitbay', area: 'Alexandria, Egypt', point: LatLng(31.2140, 29.8856), providerPlaceId: 'W1009'),
  ];

  @override
  Future<List<FoundPlace>> search(String query, {required LatLng near, int limit = 8}) async {
    await Future<void>.delayed(delay);
    final q = query.trim().toLowerCase();
    final found = places.where((p) => p.name.toLowerCase().contains(q)).toList()
      ..sort((a, b) => a.distanceKm(near).compareTo(b.distanceKm(near)));
    return found.take(limit).toList();
  }

  @override
  Future<FoundPlace?> reverse(LatLng point) async {
    await Future<void>.delayed(delay);
    FoundPlace? nearest;
    for (final p in places) {
      if (p.distanceKm(point) < 15 && (nearest == null || p.distanceKm(point) < nearest.distanceKm(point))) nearest = p;
    }
    if (nearest != null) return FoundPlace(name: nearest.name, area: nearest.area, point: point, providerPlaceId: nearest.providerPlaceId);
    // Anywhere near Cairo gets a neighbourhood name, so the mock app shows
    // a name wherever the map opens.
    if (const Distance().as(LengthUnit.Kilometer, AppMapConfig.fallbackCenter, point) < 40) {
      const areas = ['Garden City', 'Downtown', 'Dokki', 'Heliopolis', 'Maadi', 'Nasr City'];
      final i = ((point.latitude * 97 + point.longitude * 31).abs() * 10).floor() % areas.length;
      return FoundPlace(name: areas[i], area: 'Cairo, Egypt', point: point, providerPlaceId: 'R2${i.toString().padLeft(3, '0')}');
    }
    return null;
  }
}

/// "95 km", "3.4 km", "800 m"
String formatDistance(double km) {
  if (km < 1) return '${(km * 1000 / 50).round() * 50} m';
  if (km < 10) return '${km.toStringAsFixed(1)} km';
  return '${km.round()} km';
}

/// A tween between two points for the map's fly-to.
LatLng lerpLatLng(LatLng a, LatLng b, double t) =>
    LatLng(a.latitude + (b.latitude - a.latitude) * t, a.longitude + (b.longitude - a.longitude) * t);

/// Ease in-out for fly-to.
double easeInOut(double t) => t < .5 ? 4 * t * t * t : 1 - math.pow(-2 * t + 2, 3) / 2;
