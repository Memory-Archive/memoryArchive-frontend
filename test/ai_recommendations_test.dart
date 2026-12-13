import 'package:dawenha/core/constants/app_strings.dart';
import 'package:dawenha/core/networking/api_error.dart';
import 'package:dawenha/core/networking/api_result.dart';
import 'package:dawenha/features/ai_recommendations/data/data_sources/mock_ai_recommendations_remote_data_source.dart';
import 'package:dawenha/features/ai_recommendations/data/models/place_suggestion_dto.dart';
import 'package:dawenha/features/ai_recommendations/data/repositories/ai_recommendations_repository_impl.dart';
import 'package:dawenha/features/ai_recommendations/domain/entities/place_suggestion.dart';
import 'package:dawenha/features/ai_recommendations/domain/repositories/ai_recommendations_repository.dart';
import 'package:dawenha/features/ai_recommendations/presentation/cubit/suggestions_cubit.dart';
import 'package:dawenha/features/places/data/data_sources/mock_places_remote_data_source.dart';
import 'package:dawenha/features/places/data/repositories/places_repository_impl.dart';
import 'package:dawenha/features/places/domain/entities/place.dart';
import 'package:flutter_test/flutter_test.dart';

const _a = PlaceSuggestion(id: 'a', name: 'Ras Mohammed', reason: 'Reef', placeId: 'p-a');
const _b = PlaceSuggestion(id: 'b', name: 'White Desert', reason: 'Desert', placeId: 'p-b');

final _saved = SavedPlace(
  id: 's1',
  place: const Place(id: 'p-a', name: 'Ras Mohammed', latitude: 1, longitude: 2),
  status: PlaceStatus.planned,
);

class _FakeRepository implements AiRecommendationsRepository {
  ApiResult<List<PlaceSuggestion>> list = const ApiSuccess([_a, _b]);
  ApiResult<SavedPlace> saveResult = ApiSuccess(_saved);
  ApiResult<bool> rateResult = const ApiSuccess(true);
  final List<(String, int)> rated = [];

  @override
  Future<ApiResult<List<PlaceSuggestion>>> getSuggestions() async => list;

  @override
  Future<ApiResult<SavedPlace>> saveToWantToVisit(PlaceSuggestion suggestion) async => saveResult;

  @override
  Future<ApiResult<bool>> rate(PlaceSuggestion suggestion, int rating) async {
    rated.add((suggestion.feedbackId, rating));
    return rateResult;
  }
}

void main() {
  group('GET /ai/places/recommendations', () {
    test('reads {items} with area, reason and provider id', () {
      final list = parsePlaceSuggestions({
        'items': [
          {
            'name': 'Ras Mohammed',
            'address': 'South Sinai',
            'reason': 'You loved Blue Hole',
            'provider': 'google',
            'providerPlaceId': 'g1',
            'lat': 27.7,
            'lng': '34.2',
          },
          {'reason': 'no name, skipped'},
        ],
      });
      final s = list.single;
      expect(s.id, 'g1');
      expect(s.area, 'South Sinai');
      expect(s.reason, 'You loved Blue Hole');
      expect(s.latitude, 27.7);
      expect(s.longitude, 34.2);
      expect(s.feedbackId, 'g1');
    });

    test('accepts a plain list and a nested place', () {
      final list = parsePlaceSuggestions([
        {
          'place': {'id': 'p1', 'name': 'Siwa', 'address': 'Matrouh', 'latitude': 29.2, 'longitude': 25.5},
          'why': 'Quiet',
        },
      ]);
      expect(list.single.placeId, 'p1');
      expect(list.single.area, 'Matrouh');
      expect(list.single.reason, 'Quiet');
    });
  });

  group('SuggestionsCubit', () {
    late _FakeRepository repo;
    late SuggestionsCubit cubit;

    setUp(() {
      repo = _FakeRepository();
      cubit = SuggestionsCubit(repo, leaveDelay: Duration.zero);
    });

    tearDown(() => cubit.close());

    test('loads suggestions', () async {
      await cubit.load();
      expect(cubit.state.status, SuggestionsStatus.loaded);
      expect(cubit.state.suggestions, hasLength(2));
    });

    test('503, 501 and 404 are "AI is not available right now"', () async {
      for (final code in [503, 501, 404]) {
        repo.list = ApiFailure(ApiError.fromResponse(code, null));
        await cubit.load();
        expect(cubit.state.status, SuggestionsStatus.unavailable, reason: '$code');
      }
    });

    test('other failures keep the error message', () async {
      repo.list = const ApiFailure(ApiError(type: ApiErrorType.network, message: AppStrings.networkError));
      await cubit.load();
      expect(cubit.state.status, SuggestionsStatus.failure);
      expect(cubit.state.error?.message, AppStrings.networkError);
    });

    test('saving removes the card', () async {
      await cubit.load();
      final outcome = await cubit.save(_a);
      expect(outcome?.ok, isTrue);
      expect(cubit.state.suggestions.map((s) => s.id), ['b']);
      expect(cubit.state.leaving, isEmpty);
    });

    test('409 (already saved) also removes the card', () async {
      await cubit.load();
      repo.saveResult = ApiFailure(ApiError.fromResponse(409, {'message': 'Place is already saved'}));
      final outcome = await cubit.save(_a);
      expect(outcome?.ok, isTrue);
      expect(cubit.state.suggestions.map((s) => s.id), ['b']);
    });

    test('a failed save keeps the card', () async {
      await cubit.load();
      repo.saveResult = ApiFailure(ApiError.fromResponse(500, null));
      final outcome = await cubit.save(_a);
      expect(outcome?.ok, isFalse);
      expect(cubit.state.suggestions, hasLength(2));
      expect(cubit.state.saving, isEmpty);
    });

    test('rating sends feedback, and is put back on failure', () async {
      await cubit.load();
      await cubit.rate(_a, 4);
      expect(repo.rated, [('p-a', 4)]);
      expect(cubit.state.ratings['a'], 4);

      repo.rateResult = ApiFailure(ApiError.fromResponse(503, null));
      final outcome = await cubit.rate(_a, 2);
      expect(outcome?.message, AppStrings.aiUnavailable);
      expect(cubit.state.ratings['a'], 4);
    });
  });

  test('saving a mock suggestion adds it to Want to visit and it leaves the list', () async {
    final placesSource = MockPlacesRemoteDataSource();
    final places = PlacesRepositoryImpl(placesSource);
    final repo = AiRecommendationsRepositoryImpl(MockAiRecommendationsRemoteDataSource(placesSource), places);

    final before = (await repo.getSuggestions() as ApiSuccess<List<PlaceSuggestion>>).data;
    final pick = before.first;
    final saved = await repo.saveToWantToVisit(pick);
    expect(saved, isA<ApiSuccess<SavedPlace>>());
    expect((saved as ApiSuccess<SavedPlace>).data.status, PlaceStatus.planned);

    final planned = (await places.getSavedPlaces(status: PlaceStatus.planned) as ApiSuccess).data.items as List<SavedPlace>;
    expect(planned.map((p) => p.name), contains(pick.name));
    final after = (await repo.getSuggestions() as ApiSuccess<List<PlaceSuggestion>>).data;
    expect(after.map((s) => s.name), isNot(contains(pick.name)));
  });
}
