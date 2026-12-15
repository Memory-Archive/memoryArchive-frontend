import '../../../../core/networking/mock_http_error.dart';
import '../../../places/data/data_sources/places_remote_data_source.dart';
import '../../domain/entities/place_suggestion.dart';
import 'ai_recommendations_remote_data_source.dart';

/// `USE_MOCK=true`: a few sample suggestions. Places the user has already
/// saved are left out, and with no saved places the list is empty (like
/// the real service, which needs something to go on).
class MockAiRecommendationsRemoteDataSource implements AiRecommendationsRemoteDataSource {
  MockAiRecommendationsRemoteDataSource(this._places);

  final PlacesRemoteDataSource _places;

  /// Ratings sent, by provider id.
  final Map<String, int> ratings = {};

  static const List<PlaceSuggestion> _all = [
    PlaceSuggestion(
      id: 'mock-provider-ras-mohammed',
      providerPlaceId: 'mock-provider-ras-mohammed',
      provider: 'mock',
      name: 'Ras Mohammed',
      score: .93,
      distanceKm: 94.0,
      area: 'Sharm El Sheikh, South Sinai',
      reason: 'You loved the reef at Blue Hole; this one is an hour south.',
      latitude: 27.7333,
      longitude: 34.2500,
    ),
    PlaceSuggestion(
      id: 'mock-provider-white-desert',
      providerPlaceId: 'mock-provider-white-desert',
      provider: 'mock',
      name: 'White Desert',
      score: .88,
      distanceKm: 380.0,
      area: 'Farafra, New Valley',
      reason: 'Siwa is on your wish list; this is the next stop on that road.',
      latitude: 27.0981,
      longitude: 27.9897,
    ),
    PlaceSuggestion(
      id: 'mock-provider-qaitbay',
      providerPlaceId: 'mock-provider-qaitbay',
      provider: 'mock',
      name: 'Citadel of Qaitbay',
      score: .85,
      distanceKm: 3.4,
      area: 'Alexandria',
      reason: 'Your Corniche walk ended here. Worth going inside next time.',
      latitude: 31.2140,
      longitude: 29.8856,
    ),
    PlaceSuggestion(
      id: 'mock-provider-wadi-rayan',
      providerPlaceId: 'mock-provider-wadi-rayan',
      provider: 'mock',
      name: 'Wadi El Rayan',
      score: .81,
      distanceKm: 110.0,
      area: 'Faiyum',
      reason: 'Quiet water and dunes, like your favourite beach days.',
      latitude: 29.1906,
      longitude: 30.4116,
    ),
  ];

  @override
  Future<List<PlaceSuggestion>> getSuggestions() async {
    await mockDelay(700);
    final saved = await _places.getSavedPlaces(page: 1, limit: 100);
    if (saved.items.isEmpty) return const [];
    final names = {for (final s in saved.items) s.name.toLowerCase()};
    return [for (final s in _all) if (!names.contains(s.name.toLowerCase())) s];
  }

  @override
  Future<void> sendFeedback(Map<String, dynamic> body) async {
    await mockDelay(300);
    final id = body['providerPlaceId'] as String?;
    final rating = body['rating'] as int?;
    if (id == null || rating == null || rating < 1 || rating > 5) {
      throw mockHttpError('/recommendations/feedback', 400, {'message': 'Provide a rating'});
    }
    ratings[id] = rating;
  }
}
