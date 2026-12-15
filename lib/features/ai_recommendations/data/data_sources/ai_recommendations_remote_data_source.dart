import 'package:dio/dio.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/networking/json_helpers.dart';
import '../../domain/entities/place_suggestion.dart';
import '../models/place_suggestion_dto.dart';

/// `GET /recommendations` and `POST /recommendations/feedback` (DAW-88).
/// The backend asks the AI service, which answers 503 while it's down.
abstract interface class AiRecommendationsRemoteDataSource {
  Future<List<PlaceSuggestion>> getSuggestions();

  Future<void> sendFeedback(Map<String, dynamic> body);
}

class AiRecommendationsRemoteDataSourceImpl implements AiRecommendationsRemoteDataSource {
  AiRecommendationsRemoteDataSourceImpl(this._dio);

  final Dio _dio;

  @override
  Future<List<PlaceSuggestion>> getSuggestions() async {
    final response = await _dio.get<dynamic>(ApiEndpoints.recommendations, queryParameters: {'limit': 10});
    return parsePlaceSuggestions(unwrapData(response.data));
  }

  @override
  Future<void> sendFeedback(Map<String, dynamic> body) =>
      _dio.post<dynamic>(ApiEndpoints.recommendationsFeedback, data: body);
}
