import 'dart:typed_data';

import 'package:dawenha/core/di/injection.dart';
import 'package:dawenha/core/map/app_map_config.dart';
import 'package:dawenha/core/map/map_start_location.dart';
import 'package:dawenha/core/map/place_lookup.dart';
import 'package:dawenha/core/networking/api_result.dart';
import 'package:dawenha/features/places/data/data_sources/mock_places_remote_data_source.dart';
import 'package:dawenha/features/places/data/repositories/places_repository_impl.dart';
import 'package:dawenha/features/places/domain/entities/place.dart';
import 'package:dawenha/features/places/domain/repositories/places_repository.dart';
import 'package:dawenha/features/places/presentation/cubit/place_pin_cubit.dart';
import 'package:dawenha/features/places/presentation/screens/place_form_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

/// Records what Add place sends.
class _RecordingPlaces extends PlacesRepositoryImpl {
  _RecordingPlaces() : super(MockPlacesRemoteDataSource());

  NewPlaceInput? added;

  @override
  Future<ApiResult<SavedPlace>> addPlace(NewPlaceInput input) {
    added = input;
    return super.addPlace(input);
  }
}

class _FailingLookup implements PlaceLookup {
  @override
  Future<List<FoundPlace>> search(String query, {required LatLng near, int limit = 8}) async => throw Exception('offline');

  @override
  Future<FoundPlace?> reverse(LatLng point) async => throw Exception('offline');
}

/// Answers every request with [status].
class _StatusAdapter implements HttpClientAdapter {
  _StatusAdapter(this.status);

  final int status;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async =>
      ResponseBody.fromString('{"message":"x"}', status, headers: {
        Headers.contentTypeHeader: ['application/json'],
      });

  @override
  void close({bool force = false}) {}
}

MapStartLocation _at(LatLng? position) => MapStartLocation(readPosition: ({required askPermission}) async => position);

const _zamalek = LatLng(30.0609, 31.2197);

void main() {
  group('Photon answers', () {
    test('reads name, area, point and the OpenStreetMap id', () {
      final places = parsePhoton({
        'features': [
          {
            'geometry': {'coordinates': [30.4199, 29.2069]},
            'properties': {'name': 'Wadi El Rayan', 'osm_type': 'R', 'osm_id': 42, 'county': 'Faiyum', 'state': 'Faiyum', 'country': 'Egypt'},
          },
        ],
      });
      expect(places.single.name, 'Wadi El Rayan');
      expect(places.single.area, 'Faiyum, Egypt');
      expect(places.single.point, const LatLng(29.2069, 30.4199));
      expect(places.single.providerPlaceId, 'R42');
    });

    test('names a street address, skips nameless and repeated places', () {
      final places = parsePhoton({
        'features': [
          {
            'geometry': {'coordinates': [31.2, 30.0]},
            'properties': {'street': 'Shagaret El Dor', 'housenumber': '12', 'city': 'Cairo', 'country': 'Egypt', 'osm_type': 'N', 'osm_id': 1},
          },
          {'geometry': {'coordinates': [31.2, 30.0]}, 'properties': {'osm_type': 'N', 'osm_id': 2}},
          {
            'geometry': {'coordinates': [31.2, 30.0]},
            'properties': {'street': 'Shagaret El Dor', 'housenumber': '12', 'osm_type': 'N', 'osm_id': 1},
          },
        ],
      });
      expect(places.map((p) => p.name), ['12 Shagaret El Dor']);
      expect(places.single.area, 'Cairo, Egypt');
    });

    test('a city is not repeated in its own area', () {
      final places = parsePhoton({
        'features': [
          {'geometry': {'coordinates': [31.2, 30.0]}, 'properties': {'name': 'Cairo', 'state': 'Cairo', 'country': 'Egypt'}},
        ],
      });
      expect(places.single.area, 'Egypt');
    });

    test("reads the backend's lookup: saved places first, with their ids", () {
      final places = parseLookup({
        'saved': [
          {'id': 'p-1', 'name': 'Wadi Degla', 'address': 'Maadi, Cairo', 'latitude': '29.95', 'longitude': '31.31', 'provider': null, 'providerPlaceId': null, 'distanceKm': 12.5},
        ],
        'external': [
          {'name': 'Wadi El Rayan', 'address': 'Faiyum, Egypt', 'latitude': 29.2, 'longitude': 30.4, 'provider': 'osm', 'providerPlaceId': 'R42', 'category': 'natural:valley'},
        ],
        'geocoderAvailable': true,
      });
      expect(places.map((p) => p.name), ['Wadi Degla', 'Wadi El Rayan']);
      expect(places.first.placeId, 'p-1');
      expect(places.first.providerPlaceId, isNull);
      expect(places.last.placeId, isNull);
      expect(places.last.providerPlaceId, 'R42');
      expect(places.last.area, 'Faiyum, Egypt');
    });

    test("reads the backend's reverse suggestion", () {
      final poi = parseReverse({
        'pin': {'latitude': 30.04, 'longitude': 31.26},
        'suggestion': {'kind': 'poi', 'name': 'Al-Azhar Park', 'address': 'Cairo, Egypt', 'latitude': 30.0406, 'longitude': 31.2643, 'provider': 'osm', 'providerPlaceId': 'W7', 'placeId': 'p-9'},
      });
      expect(poi!.name, 'Al-Azhar Park');
      expect(poi.point, const LatLng(30.0406, 31.2643));
      expect(poi.placeId, 'p-9');
      expect(poi.providerPlaceId, 'W7');
      expect(parseReverse({'suggestion': null, 'geocoderAvailable': false}), isNull);
    });

    test('asks Photon while the backend has no lookup routes', () async {
      final dio = Dio()..httpClientAdapter = _StatusAdapter(400);
      final lookup = BackendPlaceLookup(dio, fallback: MockPlaceLookup(delay: Duration.zero));
      final found = await lookup.search('wadi', near: AppMapConfig.fallbackCenter);
      expect(found.first.name, 'Wadi Degla');
    });

    test('a server error is not hidden behind the fallback', () async {
      final dio = Dio()..httpClientAdapter = _StatusAdapter(500);
      final lookup = BackendPlaceLookup(dio, fallback: MockPlaceLookup(delay: Duration.zero));
      expect(lookup.search('wadi', near: AppMapConfig.fallbackCenter), throwsA(isA<DioException>()));
    });

    test('distances read well', () {
      expect(formatDistance(.42), '400 m');
      expect(formatDistance(3.44), '3.4 km');
      expect(formatDistance(112.4), '112 km');
    });
  });

  group('The pin', () {
    PlacePinCubit pin({LatLng? position, PlaceLookup? lookup}) => PlacePinCubit(
          lookup ?? MockPlaceLookup(delay: Duration.zero),
          PlacesRepositoryImpl(MockPlacesRemoteDataSource()),
          startLocation: _at(position),
          settleDelay: const Duration(milliseconds: 20),
          typingDelay: const Duration(milliseconds: 20),
        );

    test("opens on the phone's position and names it", () async {
      final cubit = pin(position: _zamalek);
      await cubit.start();
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(cubit.state.center, _zamalek);
      expect(cubit.state.flight, 1);
      expect(cubit.state.name, PinName.found);
      expect(cubit.state.spot!.name, 'Zamalek');
      await cubit.close();
    });

    test('opens on Cairo without a position', () async {
      final cubit = pin();
      await cubit.start();
      expect(cubit.state.center, AppMapConfig.fallbackCenter);
      await cubit.close();
    });

    test('moving lifts the pin, and the spot is named once the map stops', () async {
      final cubit = pin();
      cubit.moved(const LatLng(29.95, 31.31));
      expect(cubit.state.name, PinName.moving);
      expect(cubit.state.spot, isNull);
      cubit.moved(const LatLng(29.9516, 31.3125));
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(cubit.state.name, PinName.found);
      expect(cubit.state.spot!.name, 'Wadi Degla');
      expect(cubit.state.spot!.point, const LatLng(29.9516, 31.3125), reason: 'the spot is where the pin is');
      await cubit.close();
    });

    test('a spot with no name asks the user to name it', () async {
      final cubit = pin();
      cubit.moved(const LatLng(23.5, 27.0)); // open desert
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(cubit.state.name, PinName.none);
      await cubit.close();
    });

    test('when the lookup fails the user names the spot', () async {
      final cubit = pin(lookup: _FailingLookup());
      cubit.moved(_zamalek);
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(cubit.state.name, PinName.none);
      await cubit.close();
    });

    test('search finds places nearest first, and your own places', () async {
      final cubit = pin();
      cubit.search('wadi');
      expect(cubit.state.searching, isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(cubit.state.results.first.name, 'Wadi Degla', reason: 'nearest to Cairo');
      expect(cubit.state.results.map((p) => p.name), contains('Wadi Rum'));
      cubit.search('blue');
      await Future<void>.delayed(const Duration(milliseconds: 700));
      expect(cubit.state.savedMatches.single.place.name, 'Blue Hole');
      await cubit.close();
    });

    test('one letter does not search', () async {
      final cubit = pin();
      cubit.search('w');
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(cubit.state.searching, isFalse);
      expect(cubit.state.results, isEmpty);
      await cubit.close();
    });

    test("search says so when it can't answer", () async {
      final cubit = pin(lookup: _FailingLookup());
      cubit.search('wadi');
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(cubit.state.searchFailed, isTrue);
      await cubit.close();
    });

    test('picking a place flies there with its name', () async {
      final cubit = pin();
      final rayan = MockPlaceLookup.places.first;
      cubit.pick(rayan);
      expect(cubit.state.center, rayan.point);
      expect(cubit.state.spot, rayan);
      expect(cubit.state.flight, 1);
      expect(cubit.state.flyZoom, PlacePinCubit.placeZoom);
      await cubit.close();
    });
  });

  group('Add place screen', () {
    late _RecordingPlaces places;

    setUp(() {
      places = _RecordingPlaces();
      getIt
        ..registerSingleton<PlacesRepository>(places)
        ..registerSingleton<PlaceLookup>(MockPlaceLookup(delay: const Duration(milliseconds: 50)))
        ..registerSingleton<MapStartLocation>(_at(null));
    });

    tearDown(() => getIt.reset());

    /// The Sky background animates forever, so pumpAndSettle never returns.
    Future<void> settle(WidgetTester tester, [int ms = 1500]) async {
      for (var t = 0; t < ms; t += 50) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    Future<void> open(WidgetTester tester) async {
      // The test font is far wider than the app's, so flutter_map's own
      // credit line overflows the card in tests (not in the app).
      final previous = FlutterError.onError;
      FlutterError.onError = (details) {
        if (details.exceptionAsString().contains('overflowed')) return;
        previous?.call(details);
      };
      addTearDown(() => FlutterError.onError = previous);
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final router = GoRouter(routes: [
        GoRoute(
          path: '/',
          builder: (context, _) => Scaffold(
            body: Center(child: TextButton(onPressed: () => context.push('/new'), child: const Text('open'))),
          ),
        ),
        GoRoute(path: '/new', builder: (_, _) => const PlaceFormScreen()),
      ]);
      addTearDown(router.dispose);
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.tap(find.text('open'));
      await settle(tester);
    }

    testWidgets('no coordinate boxes: the name comes from the pin', (tester) async {
      await open(tester);
      expect(find.text('Latitude'), findsNothing);
      expect(find.text('City · Country'), findsNothing);
      expect(find.text('Search a place, or move the map'), findsOneWidget);
      expect(find.text('Cairo, Egypt · from the pin'), findsOneWidget);
      expect(find.text('Rename'), findsOneWidget);
    });

    testWidgets('search, pick, use this spot, then light the star', (tester) async {
      await open(tester);
      await tester.tap(find.text('Search a place, or move the map'));
      await settle(tester, 500);
      expect(find.text('Use my current location'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'wadi');
      await settle(tester, 1000);
      expect(find.text('ON THE MAP'), findsOneWidget);
      await tester.tap(find.text('Wadi El Rayan', findRichText: true));
      await settle(tester);

      expect(find.text('Use this spot'), findsOneWidget);
      await tester.tap(find.text('Use this spot'));
      await settle(tester);

      expect(find.text('Wadi El Rayan'), findsWidgets, reason: 'on the pin and in the name card');
      expect(find.text('Faiyum, Egypt · from the pin'), findsOneWidget);
      await tester.ensureVisible(find.text('✦ Light this star'));
      await tester.tap(find.text('✦ Light this star'));
      await settle(tester);

      expect(find.text('open'), findsOneWidget, reason: 'saving closes Add place');
      final added = places.added!;
      expect(added.name, 'Wadi El Rayan');
      expect(added.address, 'Faiyum, Egypt');
      expect(added.latitude, closeTo(29.2069, 1e-6));
      expect(added.longitude, closeTo(30.4199, 1e-6));
      expect(added.provider, 'osm');
      expect(added.providerPlaceId, 'R1001');
      expect(added.status, PlaceStatus.visited);
    });

    testWidgets('a renamed place is saved without the map id', (tester) async {
      await open(tester);
      await tester.tap(find.text('Rename'));
      await settle(tester, 300);
      await tester.enterText(find.byType(TextField).first, 'Our rooftop');
      await tester.tap(find.text('✧ Want to go'));
      await settle(tester, 300);
      await tester.ensureVisible(find.text('✧ Save to Want to go'));
      await tester.tap(find.text('✧ Save to Want to go'));
      await settle(tester);

      final added = places.added!;
      expect(added.name, 'Our rooftop');
      expect(added.providerPlaceId, isNull);
      expect(added.provider, isNull);
      expect(added.status, PlaceStatus.planned);
    });

    testWidgets('picking one of your own places opens it instead of adding it again', (tester) async {
      await open(tester);
      await tester.tap(find.text('Search a place, or move the map'));
      await settle(tester, 300);
      await tester.enterText(find.byType(TextField), 'blue');
      await settle(tester, 1500);
      expect(find.text('YOUR PLACES'), findsOneWidget);
      expect(find.text('Visited'), findsOneWidget);
    });
  });
}
