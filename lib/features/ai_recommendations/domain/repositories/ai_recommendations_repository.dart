import '../../../../core/networking/api_result.dart';
import '../../../places/domain/entities/place.dart';
import '../entities/place_suggestion.dart';

abstract interface class AiRecommendationsRepository {
  /// `GET /ai/places/recommendations`
  Future<ApiResult<List<PlaceSuggestion>>> getSuggestions();

  /// Adds the suggestion to the user's "Want to visit" list:
  /// `POST /saved-places` with `status: planned`. When the place isn't on the
  /// server yet, it is created first with `POST /places` (find-or-create by
  /// provider id).
  Future<ApiResult<SavedPlace>> saveToWantToVisit(PlaceSuggestion suggestion);

  /// `POST /ai/places/recommendations/feedback` with
  /// `{ providerPlaceId, rating }` (1–5).
  Future<ApiResult<bool>> rate(PlaceSuggestion suggestion, int rating);
}
