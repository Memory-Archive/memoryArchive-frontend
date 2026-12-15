import '../../../../core/networking/api_result.dart';
import '../../../../core/networking/json_helpers.dart';
import '../../../../core/networking/safe_api_call.dart';
import '../../../places/domain/entities/place.dart';
import '../../../places/domain/repositories/places_repository.dart';
import '../../domain/entities/place_suggestion.dart';
import '../../domain/repositories/ai_recommendations_repository.dart';
import '../data_sources/ai_recommendations_remote_data_source.dart';

class AiRecommendationsRepositoryImpl implements AiRecommendationsRepository {
  AiRecommendationsRepositoryImpl(this._remote, this._places);

  final AiRecommendationsRemoteDataSource _remote;

  /// Saving goes through the Places feature (`/places`, `/saved-places`).
  final PlacesRepository _places;

  @override
  Future<ApiResult<List<PlaceSuggestion>>> getSuggestions() => safeApiCall(_remote.getSuggestions);

  @override
  Future<ApiResult<SavedPlace>> saveToWantToVisit(PlaceSuggestion suggestion) async {
    var placeId = suggestion.placeId;
    if (placeId == null) {
      final lat = suggestion.latitude, lng = suggestion.longitude;
      if (lat == null || lng == null) {
        return safeApiCall(() => throw DtoParsingException('PlaceSuggestion: no placeId and no position'));
      }
      final created = await _places.createPlace(PlaceInput(
        name: suggestion.name,
        address: suggestion.area,
        latitude: lat,
        longitude: lng,
        provider: suggestion.provider,
        providerPlaceId: suggestion.providerPlaceId,
      ));
      switch (created) {
        case ApiSuccess(:final data):
          placeId = data.id;
        case ApiFailure(:final error):
          return ApiFailure(error);
      }
    }
    return _places.savePlace(placeId, PlaceStatus.planned);
  }

  @override
  Future<ApiResult<bool>> rate(PlaceSuggestion suggestion, int rating) => safeApiCall(() async {
        await _remote.sendFeedback({'providerPlaceId': suggestion.feedbackId, 'rating': rating});
        return true;
      });
}
