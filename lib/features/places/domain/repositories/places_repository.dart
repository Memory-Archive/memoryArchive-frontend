import '../../../../core/media/picked_photo.dart';
import '../../../../core/networking/api_result.dart';
import '../../../../core/networking/paged.dart';
import '../entities/place.dart';

abstract interface class PlacesRepository {
  /// `GET /saved-places` (the user's own places, newest first).
  Future<ApiResult<Paged<SavedPlace>>> getSavedPlaces({
    int page = 1,
    int limit = 50,
    PlaceStatus? status,
    bool favouritesOnly = false,
  });

  /// `GET /saved-places/:savedPlaceId`
  Future<ApiResult<SavedPlace>> getSavedPlace(String id);

  /// `GET /places?q=` (all places, by name).
  Future<ApiResult<List<Place>>> searchPlaces(String query);

  /// `GET /places?lat=&lng=&radiusKm=` (nearest first). Used to turn the
  /// GPS position of a photo into a place.
  Future<ApiResult<List<Place>>> nearbyPlaces(double latitude, double longitude, {double radiusKm = 1});

  /// `POST /places` (find-or-create) only. Used by New memory, where the
  /// place just needs an id for `memories.placeId`.
  Future<ApiResult<Place>> createPlace(PlaceInput input);

  /// `POST /places` (find-or-create), then `POST /saved-places`.
  Future<ApiResult<SavedPlace>> addPlace(NewPlaceInput input);

  /// `POST /saved-places` for a place that already exists.
  Future<ApiResult<SavedPlace>> savePlace(String placeId, PlaceStatus status);

  /// `PATCH /saved-places/:savedPlaceId` (notes and status; the place's own
  /// name and position are shared and can't be edited).
  Future<ApiResult<SavedPlace>> updateSavedPlace(String id, {required PlaceStatus status, String? notes});

  /// `PATCH /saved-places/:savedPlaceId` with `{ isFavourite }`.
  Future<ApiResult<bool>> setFavourite(String id, bool isFavourite);

  /// `DELETE /saved-places/:savedPlaceId`
  Future<ApiResult<bool>> removeSavedPlace(String id);

  /// `PUT /saved-places/:savedPlaceId/cover` (multipart, field `cover`).
  /// Replaces any earlier cover and returns the saved place with its new
  /// `coverUrl`. [onProgress] gets 0 to 1 while the file is sent.
  Future<ApiResult<SavedPlace>> uploadCover(
    String savedPlaceId,
    PickedPhoto photo, {
    void Function(double progress)? onProgress,
  });

  /// `DELETE /saved-places/:savedPlaceId/cover`: the saved place, now
  /// without a cover.
  Future<ApiResult<SavedPlace>> removeCover(String savedPlaceId);
}
