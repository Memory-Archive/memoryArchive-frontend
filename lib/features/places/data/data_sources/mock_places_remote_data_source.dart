import 'package:dio/dio.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/media/picked_photo.dart';
import '../../../../core/networking/mock_http_error.dart';
import '../../../../core/networking/paged.dart';
import '../../domain/entities/place.dart';
import 'places_remote_data_source.dart';

/// Sample places for `USE_MOCK=true`, matching the designs.
class MockPlacesRemoteDataSource implements PlacesRemoteDataSource {
  int _nextId = 10;

  final List<Place> _places = [
    const Place(id: 'mock-place-1', name: 'Blue Hole', address: 'Dahab, South Sinai', latitude: 28.5722, longitude: 34.5372),
    const Place(id: 'mock-place-2', name: 'Alexandria Corniche', address: 'Alexandria', latitude: 31.2135, longitude: 29.8856),
    const Place(id: 'mock-place-3', name: 'Siwa Oasis', address: 'Matrouh', latitude: 29.2032, longitude: 25.5195),
  ];

  late final List<SavedPlace> _saved = [
    SavedPlace(
      id: 'mock-saved-1',
      place: _places[0],
      status: PlaceStatus.visited,
      notes: 'Go before 9 when the tour buses arrive. The café on the left has the best view.',
      isFavourite: true,
      createdAt: DateTime(2023, 11, 15),
      coverUrl: _sampleCovers[0],
    ),
    SavedPlace(id: 'mock-saved-2', place: _places[1], status: PlaceStatus.visited, createdAt: DateTime(2024, 5, 2)),
    SavedPlace(id: 'mock-saved-3', place: _places[2], status: PlaceStatus.planned, isFavourite: true, createdAt: DateTime(2026, 1, 9)),
  ];

  @override
  Future<Paged<SavedPlace>> getSavedPlaces({
    required int page,
    required int limit,
    String? status,
    bool favouritesOnly = false,
  }) async {
    await mockDelay(400);
    final items = _saved
        .where((s) => status == null || s.status.apiValue == status)
        .where((s) => !favouritesOnly || s.isFavourite)
        .toList();
    return Paged(items: items, page: 1, totalPages: 1, total: items.length);
  }

  @override
  Future<SavedPlace> getSavedPlace(String id) async {
    await mockDelay(300);
    return _find(id);
  }

  @override
  Future<Paged<Place>> searchPlaces(String query) async {
    await mockDelay(300);
    final q = query.toLowerCase();
    final items = _places.where((p) => p.name.toLowerCase().contains(q)).toList();
    return Paged(items: items, page: 1, totalPages: 1, total: items.length);
  }

  @override
  Future<Paged<Place>> nearbyPlaces(double latitude, double longitude, double radiusKm) async {
    await mockDelay(300);
    // Rough check (1° ≈ 111 km) is enough for sample data.
    final items = _places
        .where((p) => (p.latitude - latitude).abs() * 111 <= radiusKm && (p.longitude - longitude).abs() * 111 <= radiusKm)
        .toList();
    return Paged(items: items, page: 1, totalPages: 1, total: items.length);
  }

  @override
  Future<Place> createPlace(Map<String, dynamic> body) async {
    await mockDelay(300);
    final place = Place(
      id: 'mock-place-${_nextId++}',
      name: body['name'] as String,
      address: body['address'] as String?,
      latitude: (body['latitude'] as num).toDouble(),
      longitude: (body['longitude'] as num).toDouble(),
    );
    _places.add(place);
    return place;
  }

  @override
  Future<SavedPlace> createSavedPlace(Map<String, dynamic> body) async {
    await mockDelay(300);
    final placeId = body['placeId'] as String;
    if (_saved.any((s) => s.place.id == placeId)) {
      throw mockHttpError(ApiEndpoints.savedPlaces, 409, {'message': 'Place is already saved'});
    }
    final saved = SavedPlace(
      id: 'mock-saved-${_nextId++}',
      place: _places.firstWhere((p) => p.id == placeId),
      status: PlaceStatus.fromApi(body['status'] as String?),
      notes: body['notes'] as String?,
      createdAt: DateTime.now(),
    );
    _saved.insert(0, saved);
    return saved;
  }

  @override
  Future<SavedPlace> updateSavedPlace(String id, Map<String, dynamic> body) async {
    await mockDelay(300);
    final index = _saved.indexWhere((s) => s.id == id);
    final old = _find(id);
    final updated = SavedPlace(
      id: old.id,
      place: old.place,
      status: body.containsKey('status') ? PlaceStatus.fromApi(body['status'] as String?) : old.status,
      notes: body.containsKey('notes') ? body['notes'] as String? : old.notes,
      targetDate: old.targetDate,
      isFavourite: body.containsKey('isFavourite') ? body['isFavourite'] as bool : old.isFavourite,
      createdAt: old.createdAt,
      coverUrl: old.coverUrl,
    );
    _saved[index] = updated;
    return updated;
  }

  @override
  Future<void> deleteSavedPlace(String id) async {
    await mockDelay(300);
    _saved.removeWhere((s) => s.id == id);
  }

  /// The mock can't serve the picked file, so a cover is one of the bundled
  /// photos (a different one each time, so the change is visible).
  static const List<String> _sampleCovers = [
    'assets/images/sample_memory_1.jpeg',
    'assets/images/sample_memory_2.jpeg',
    'assets/images/sample_memory_3.jpeg',
  ];
  int _nextCover = 1;

  /// Pretends to upload in 10 steps. Error paths, to try without a backend:
  /// a file named `fail...` gives a 500, `offline...` a network error,
  /// `toobig...` the backend's 413, `cloud...` its 502 (Cloudinary failed)
  /// and `busy...` its 503 with `Retry-After: 5`. Nothing is sent anywhere.
  @override
  Future<SavedPlace> removeCover(String id) async {
    await mockDelay(400);
    final index = _saved.indexWhere((s) => s.id == id);
    if (index < 0) throw mockHttpError(ApiEndpoints.savedPlaceCover(id), 404, {'message': 'Saved place not found'});
    final old = _saved[index];
    final updated = SavedPlace(
      id: old.id,
      place: old.place,
      status: old.status,
      notes: old.notes,
      targetDate: old.targetDate,
      isFavourite: old.isFavourite,
      createdAt: old.createdAt,
    );
    _saved[index] = updated;
    return updated;
  }

  @override
  Future<SavedPlace> uploadCover(String id, PickedPhoto photo, {void Function(double progress)? onProgress}) async {
    final path = ApiEndpoints.savedPlaceCover(id);
    // On the web, image_picker renames a resized photo to `scaled_<name>`.
    final name = photo.name.toLowerCase().replaceFirst(RegExp('^scaled_'), '');
    for (var step = 1; step <= 10; step++) {
      await mockDelay(120);
      onProgress?.call(step / 10);
      if (step == 4 && name.startsWith('offline')) {
        throw DioException(
          requestOptions: RequestOptions(path: path),
          type: DioExceptionType.connectionError,
        );
      }
    }
    if (name.startsWith('fail')) throw mockHttpError(path, 500, {'message': 'Internal server error'});
    if (name.startsWith('toobig')) {
      throw mockHttpError(path, 413, {'message': 'File too large', 'details': {'field': 'cover'}});
    }
    if (name.startsWith('cloud')) throw mockHttpError(path, 502, {'message': 'Photo upload failed, please try again'});
    if (name.startsWith('busy')) {
      final request = RequestOptions(path: path);
      throw DioException(
        requestOptions: request,
        type: DioExceptionType.badResponse,
        response: Response<dynamic>(
          requestOptions: request,
          statusCode: 503,
          data: {'message': 'This item is busy right now. Please try again in a moment.'},
          headers: Headers.fromMap({
            'retry-after': ['5'],
          }),
        ),
      );
    }
    final index = _saved.indexWhere((s) => s.id == id);
    final old = _find(id);
    final updated = old.copyWith(coverUrl: _sampleCovers[_nextCover++ % _sampleCovers.length]);
    _saved[index] = updated;
    return updated;
  }

  SavedPlace _find(String id) => _saved.firstWhere(
        (s) => s.id == id,
        orElse: () => throw mockHttpError(ApiEndpoints.savedPlace(id), 404, {'message': 'Saved place not found'}),
      );
}
