import 'package:dio/dio.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/media/picked_photo.dart';
import '../../../../core/networking/json_helpers.dart';
import '../../../../core/networking/paged.dart';
import '../../domain/entities/place.dart';
import '../models/place_dto.dart';

/// `/places` is built on the backend (search, find-or-create, get by id).
/// `/saved-places` answers 501 on `main`; it's built on the
/// `api/saved-places` branch and works as soon as that is merged.
abstract interface class PlacesRemoteDataSource {
  Future<Paged<SavedPlace>> getSavedPlaces({
    required int page,
    required int limit,
    String? status,
    bool favouritesOnly = false,
  });

  Future<SavedPlace> getSavedPlace(String id);

  Future<Paged<Place>> searchPlaces(String query);

  Future<Paged<Place>> nearbyPlaces(double latitude, double longitude, double radiusKm);

  Future<Place> createPlace(Map<String, dynamic> body);

  Future<SavedPlace> createSavedPlace(Map<String, dynamic> body);

  Future<SavedPlace> updateSavedPlace(String id, Map<String, dynamic> body);

  Future<void> deleteSavedPlace(String id);

  /// `PUT /saved-places/:id/cover`, multipart, file in the field `cover`.
  /// [onProgress] gets 0 to 1 while the file is sent.
  Future<SavedPlace> uploadCover(String id, PickedPhoto photo, {void Function(double progress)? onProgress});

  /// `DELETE /saved-places/:id/cover`: the saved place without its cover.
  Future<SavedPlace> removeCover(String id);
}

class PlacesRemoteDataSourceImpl implements PlacesRemoteDataSource {
  PlacesRemoteDataSourceImpl(this._dio);

  final Dio _dio;

  @override
  Future<Paged<SavedPlace>> getSavedPlaces({
    required int page,
    required int limit,
    String? status,
    bool favouritesOnly = false,
  }) async {
    final response = await _dio.get<dynamic>(
      ApiEndpoints.savedPlaces,
      queryParameters: {
        'page': page,
        'limit': limit,
        'status': ?status,
        if (favouritesOnly) 'favourite': 'true',
      },
    );
    return parseSavedPlacePage(unwrapData(response.data));
  }

  @override
  Future<SavedPlace> getSavedPlace(String id) async {
    final response = await _dio.get<dynamic>(ApiEndpoints.savedPlace(id));
    return parseSavedPlace(unwrapData(response.data));
  }

  @override
  Future<Paged<Place>> searchPlaces(String query) async {
    final response = await _dio.get<dynamic>(
      ApiEndpoints.places,
      queryParameters: {'q': query, 'limit': 20},
    );
    return parsePaged(unwrapData(response.data), parsePlaceJson, 'places');
  }

  @override
  Future<Paged<Place>> nearbyPlaces(double latitude, double longitude, double radiusKm) async {
    final response = await _dio.get<dynamic>(
      ApiEndpoints.places,
      queryParameters: {'lat': latitude, 'lng': longitude, 'radiusKm': radiusKm, 'limit': 5},
    );
    return parsePaged(unwrapData(response.data), parsePlaceJson, 'places');
  }

  @override
  Future<Place> createPlace(Map<String, dynamic> body) async {
    final response = await _dio.post<dynamic>(ApiEndpoints.places, data: body);
    return parsePlace(unwrapData(response.data));
  }

  @override
  Future<SavedPlace> createSavedPlace(Map<String, dynamic> body) async {
    final response = await _dio.post<dynamic>(ApiEndpoints.savedPlaces, data: body);
    return parseSavedPlace(unwrapData(response.data));
  }

  @override
  Future<SavedPlace> updateSavedPlace(String id, Map<String, dynamic> body) async {
    final response = await _dio.patch<dynamic>(ApiEndpoints.savedPlace(id), data: body);
    return parseSavedPlace(unwrapData(response.data));
  }

  @override
  Future<void> deleteSavedPlace(String id) => _dio.delete<dynamic>(ApiEndpoints.savedPlace(id));

  /// Response: `{ message: "Cover photo updated", data: { savedPlace } }`.
  @override
  Future<SavedPlace> removeCover(String id) async {
    final response = await _dio.delete<dynamic>(ApiEndpoints.savedPlaceCover(id));
    return parseSavedPlace(unwrapData(response.data));
  }

  @override
  Future<SavedPlace> uploadCover(String id, PickedPhoto photo, {void Function(double progress)? onProgress}) async {
    Future<Response<dynamic>> send() => _dio.put<dynamic>(
          ApiEndpoints.savedPlaceCover(id),
          // A new FormData each time: dio can't send the same one twice.
          data: FormData.fromMap({
            ApiEndpoints.savedPlaceCoverField: MultipartFile.fromBytes(
              photo.bytes,
              filename: photo.name,
              contentType: DioMediaType.parse(photo.mimeType),
            ),
          }),
          onSendProgress: (sent, total) {
            if (onProgress != null && total > 0) onProgress((sent / total).clamp(0.0, 1.0));
          },
        );

    Response<dynamic> response;
    try {
      response = await send();
    } on DioException catch (exception) {
      // When the access token has expired, AuthInterceptor refreshes it and
      // repeats the request with the same, already-sent FormData, which dio
      // refuses with a StateError. The new token is saved by then, so send
      // the photo once more with a fresh form.
      if (exception.error is! StateError) rethrow;
      response = await send();
    }
    return parseSavedPlace(unwrapData(response.data));
  }
}
