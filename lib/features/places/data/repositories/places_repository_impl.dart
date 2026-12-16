import '../../../../core/media/picked_photo.dart';
import '../../../../core/networking/api_error.dart';
import '../../../../core/networking/api_result.dart';
import '../../../../core/networking/paged.dart';
import '../../../../core/networking/safe_api_call.dart';
import '../../domain/entities/place.dart';
import '../../domain/entities/place_cover.dart';
import '../../domain/repositories/places_repository.dart';
import '../data_sources/places_remote_data_source.dart';

class PlacesRepositoryImpl implements PlacesRepository {
  PlacesRepositoryImpl(this._remote);

  final PlacesRemoteDataSource _remote;

  @override
  Future<ApiResult<Paged<SavedPlace>>> getSavedPlaces({
    int page = 1,
    int limit = 50,
    PlaceStatus? status,
    bool favouritesOnly = false,
  }) =>
      safeApiCall(() => _remote.getSavedPlaces(
            page: page,
            limit: limit,
            status: status?.apiValue,
            favouritesOnly: favouritesOnly,
          ));

  @override
  Future<ApiResult<SavedPlace>> getSavedPlace(String id) => safeApiCall(() => _remote.getSavedPlace(id));

  @override
  Future<ApiResult<List<Place>>> searchPlaces(String query) =>
      safeApiCall(() async => (await _remote.searchPlaces(query.trim())).items);

  @override
  Future<ApiResult<List<Place>>> nearbyPlaces(double latitude, double longitude, {double radiusKm = 1}) =>
      safeApiCall(() async => (await _remote.nearbyPlaces(latitude, longitude, radiusKm)).items);

  @override
  Future<ApiResult<Place>> createPlace(PlaceInput input) => safeApiCall(() => _remote.createPlace(input.toJson()));

  @override
  Future<ApiResult<SavedPlace>> addPlace(NewPlaceInput input) => safeApiCall(() async {
        // A place already in our database is saved as it is. One found on
        // the map carries its OpenStreetMap id, so the backend returns the
        // existing place if someone already added it. Without either the
        // backend always creates a new row.
        final existingId = input.placeId;
        final placeId = existingId ?? (await _remote.createPlace(PlaceInput(
          name: input.name,
          address: input.address,
          latitude: input.latitude,
          longitude: input.longitude,
          provider: input.provider,
          providerPlaceId: input.providerPlaceId,
        ).toJson())).id;
        return _remote.createSavedPlace({
          'placeId': placeId,
          'status': input.status.apiValue,
          'notes': _orNull(input.notes),
        });
      });

  @override
  Future<ApiResult<SavedPlace>> savePlace(String placeId, PlaceStatus status) =>
      safeApiCall(() => _remote.createSavedPlace({'placeId': placeId, 'status': status.apiValue}));

  @override
  Future<ApiResult<SavedPlace>> updateSavedPlace(String id, {required PlaceStatus status, String? notes}) =>
      safeApiCall(() => _remote.updateSavedPlace(id, {'status': status.apiValue, 'notes': _orNull(notes)}));

  @override
  Future<ApiResult<bool>> setFavourite(String id, bool isFavourite) => safeApiCall(() async {
        await _remote.updateSavedPlace(id, {'isFavourite': isFavourite});
        return isFavourite;
      });

  @override
  Future<ApiResult<bool>> removeSavedPlace(String id) => safeApiCall(() async {
        await _remote.deleteSavedPlace(id);
        return true;
      });

  @override
  Future<ApiResult<SavedPlace>> uploadCover(
    String savedPlaceId,
    PickedPhoto photo, {
    void Function(double progress)? onProgress,
  }) async {
    final result = await safeApiCall(() => _remote.uploadCover(savedPlaceId, photo, onProgress: onProgress));
    if (result case ApiFailure(:final error)) return ApiFailure(_coverError(error));
    return result;
  }

  @override
  Future<ApiResult<SavedPlace>> removeCover(String savedPlaceId) => safeApiCall(() => _remote.removeCover(savedPlaceId));

  /// Clear messages for the cover upload's errors. The backend's own 400
  /// messages (wrong type, not an image) are already readable and kept.
  static ApiError _coverError(ApiError error) => switch (error) {
        // 413 from multer or a proxy in front of the server.
        ApiError(statusCode: 413) => error.copyWith(message: PlaceCover.tooBigMessage),
        ApiError(type: ApiErrorType.notImplemented) => error.copyWith(message: 'Cover photos are coming soon.'),
        ApiError(type: ApiErrorType.notFound) =>
          error.copyWith(message: "This place isn't in your list any more, so its cover can't be changed."),
        ApiError(type: ApiErrorType.unauthorized) => error.copyWith(message: 'Your session has ended. Log in again to upload the cover.'),
        // A 503 keeps the backend's own "busy, try again in a moment".
        ApiError(type: ApiErrorType.server, :final statusCode) when statusCode != 503 => error.copyWith(message: "The cover couldn't be uploaded. Please try again."),
        _ => error,
      };

  static String? _orNull(String? text) {
    final value = text?.trim();
    return (value == null || value.isEmpty) ? null : value;
  }
}
