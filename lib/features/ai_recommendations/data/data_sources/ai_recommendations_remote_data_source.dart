import 'package:dio/dio.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/networking/json_helpers.dart';
import '../../domain/entities/place_suggestion.dart';
import '../models/place_suggestion_dto.dart';

/// `/ai/places/recommendations`. Not built on the backend yet; until it is,
/// the section shows "AI is not available right now".
abstract interface class AiRecommendationsRemoteDataSource {
  Future<List<PlaceSuggestion>> getSuggestions();

  Future<void> sendFeedback(Map<String, dynamic> body);
}

class AiRecommendationsRemoteDataSourceImpl implements AiRecommendationsRemoteDataSource {
  AiRecommendationsRemoteDataSourceImpl(this._dio);

  final Dio _dio;

  @override
  Future<List<PlaceSuggestion>> getSuggestions() async {
    final response = await _dio.get<dynamic>(ApiEndpoints.aiPlaceRecommendations, queryParameters: {'limit': 10});
    return parsePlaceSuggestions(unwrapData(response.data));
  }

  @override
  Future<void> sendFeedback(Map<String, dynamic> body) =>
      _dio.post<dynamic>(ApiEndpoints.aiPlaceRecommendationsFeedback, data: body);
}
