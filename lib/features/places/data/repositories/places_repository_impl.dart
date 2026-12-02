import '../../../../core/networking/api_result.dart';
import '../../../../core/networking/paged.dart';
import '../../../../core/networking/safe_api_call.dart';
import '../../domain/entities/place.dart';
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
        // Places added by hand have no provider id, so the backend always
        // creates a new row for them.
        final place = await _remote.createPlace(PlaceInput(
          name: input.name,
          address: input.address,
          latitude: input.latitude,
          longitude: input.longitude,
        ).toJson());
        return _remote.createSavedPlace({
          'placeId': place.id,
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

  static String? _orNull(String? text) {
    final value = text?.trim();
    return (value == null || value.isEmpty) ? null : value;
  }
}
