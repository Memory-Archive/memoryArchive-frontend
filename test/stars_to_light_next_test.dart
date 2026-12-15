import 'package:dawenha/core/constants/app_strings.dart';
import 'package:dawenha/core/networking/api_error.dart';
import 'package:dawenha/core/networking/api_result.dart';
import 'package:dawenha/features/ai_recommendations/data/models/place_suggestion_dto.dart';
import 'package:dawenha/features/ai_recommendations/domain/entities/place_suggestion.dart';
import 'package:dawenha/features/ai_recommendations/domain/repositories/ai_recommendations_repository.dart';
import 'package:dawenha/features/ai_recommendations/presentation/cubit/suggestions_cubit.dart';
import 'package:dawenha/features/ai_recommendations/presentation/widgets/stars_to_light_next.dart';
import 'package:dawenha/features/places/domain/entities/place.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

class _FakeRecommendations implements AiRecommendationsRepository {
  ApiResult<List<PlaceSuggestion>> next = const ApiSuccess([]);
  final List<String> saved = [];

  @override
  Future<ApiResult<List<PlaceSuggestion>>> getSuggestions() async => next;

  @override
  Future<ApiResult<SavedPlace>> saveToWantToVisit(PlaceSuggestion suggestion) async {
    saved.add(suggestion.id);
    return ApiSuccess(SavedPlace(
      id: 'sp-${suggestion.id}',
      place: Place(id: suggestion.placeId ?? 'p', name: suggestion.name, latitude: 0, longitude: 0),
      status: PlaceStatus.planned,
    ));
  }

  @override
  Future<ApiResult<bool>> rate(PlaceSuggestion suggestion, int rating) async => const ApiSuccess(true);
}

const _rasAbuGalum = PlaceSuggestion(
  id: 'cat-ras-abu-galum',
  placeId: 'p-1',
  providerPlaceId: 'cat-ras-abu-galum',
  name: 'Ras Abu Galum',
  area: 'South Sinai',
  reason: 'Because you visited Dahab',
  distanceKm: 22.4,
  score: .91,
);

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  test('reads the backend answer: place, reason, score, distanceKm', () {
    final picks = parsePlaceSuggestions({
      'items': [
        {
          'place': {
            'id': 'p-1',
            'name': 'Ras Abu Galum',
            'address': 'South Sinai',
            'latitude': 28.6,
            'longitude': 34.5,
            'provider': 'curated',
            'providerPlaceId': 'cat-ras-abu-galum',
          },
          'reason': 'Because you visited Dahab',
          'score': 0.91,
          'distanceKm': 22.4,
        },
      ],
    });
    final pick = picks.single;
    expect(pick.name, 'Ras Abu Galum');
    expect(pick.area, 'South Sinai');
    expect(pick.placeId, 'p-1');
    expect(pick.feedbackId, 'cat-ras-abu-galum');
    expect(pick.score, .91);
    expect(pick.distanceKm, 22.4);
  });

  Future<_FakeRecommendations> pump(WidgetTester tester, ApiResult<List<PlaceSuggestion>> answer, {VoidCallback? onSaved}) async {
    final repo = _FakeRecommendations()..next = answer;
    final cubit = SuggestionsCubit(repo, leaveDelay: Duration.zero)..load();
    addTearDown(cubit.close);
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(brightness: Brightness.dark),
      home: Scaffold(
        body: BlocProvider.value(
          value: cubit,
          child: Align(alignment: Alignment.bottomCenter, child: StarsToLightNext(onSaved: onSaved ?? () {})),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    return repo;
  }

  testWidgets('shows the picks with why and how far', (tester) async {
    await pump(tester, const ApiSuccess([_rasAbuGalum]));
    expect(find.text('1 pick'), findsOneWidget);
    expect(find.textContaining('Ras Abu Galum'), findsOneWidget);
    expect(find.text('✦ Because you visited Dahab'), findsOneWidget);
    expect(find.text('22 km away'), findsOneWidget);
  });

  testWidgets('+ adds it to Want to go and it leaves the row', (tester) async {
    var saved = false;
    final repo = await pump(tester, const ApiSuccess([_rasAbuGalum]), onSaved: () => saved = true);
    await tester.tap(find.byTooltip('Add Ras Abu Galum to Want to go'));
    await tester.pumpAndSettle(const Duration(seconds: 4));
    expect(repo.saved, ['cat-ras-abu-galum']);
    expect(saved, isTrue);
    expect(find.text('No picks yet'), findsOneWidget);
  });

  testWidgets('tapping a card explains the pick', (tester) async {
    await pump(tester, const ApiSuccess([_rasAbuGalum]));
    await tester.tap(find.text('✦ Because you visited Dahab'));
    await tester.pumpAndSettle();
    expect(find.text('PICKED FOR YOU'), findsOneWidget);
    expect(find.text('91% your kind of place'), findsOneWidget);
    expect(find.text('+ Add to Want to go'), findsOneWidget);
  });

  testWidgets('Add to Want to go in the sheet saves the pick and closes the sheet', (tester) async {
    var saved = false;
    final repo = await pump(tester, const ApiSuccess([_rasAbuGalum]), onSaved: () => saved = true);
    await tester.tap(find.text('✦ Because you visited Dahab'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('+ Add to Want to go'));
    await tester.pumpAndSettle(const Duration(seconds: 4));
    expect(repo.saved, ['cat-ras-abu-galum']);
    expect(saved, isTrue);
    expect(find.text('PICKED FOR YOU'), findsNothing);
  });

  testWidgets('the AI service being down says so, with Try again', (tester) async {
    await pump(tester, ApiFailure(ApiError.fromResponse(503, {'message': 'Recommendations are unavailable'})));
    expect(find.text(AppStrings.aiUnavailable), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });
}
