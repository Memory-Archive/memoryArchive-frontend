import 'dart:async';

import 'package:dawenha/core/map/app_map.dart';
import 'package:dawenha/core/map/app_map_config.dart';
import 'package:dawenha/core/map/map_start_location.dart';
import 'package:dawenha/core/networking/api_error.dart';
import 'package:dawenha/core/networking/api_result.dart';
import 'package:dawenha/core/sky/sky_theme.dart';
import 'package:dawenha/features/map/domain/entities/map_place.dart';
import 'package:dawenha/features/map/domain/repositories/map_repository.dart';
import 'package:dawenha/features/map/presentation/cubit/map_cubit.dart';
import 'package:dawenha/features/places/domain/entities/place.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

const _alexandria = LatLng(31.2135, 29.8856);

class _FakeMapRepository implements MapRepository {
  _FakeMapRepository(this.result);

  final ApiResult<List<MapPlace>> result;

  @override
  Future<ApiResult<List<MapPlace>>> getMapPlaces() async => result;
}

/// Counts how often the map asked for the phone's position, and how.
class _PositionReads {
  int count = 0;
  bool? askedPermission;
}

MapStartLocation _startLocation(LatLng? position, [_PositionReads? reads]) => MapStartLocation(
      readPosition: ({required askPermission}) async {
        reads
          ?..count += 1
          ..askedPermission = askPermission;
        return position;
      },
    );

const _savedPlace = MapPlace(
  savedPlace: SavedPlace(
    id: 'saved-1',
    status: PlaceStatus.visited,
    place: Place(id: 'place-1', name: 'Siwa Oasis', latitude: 29.2032, longitude: 25.5195),
  ),
);

void main() {
  group('MapStartLocation', () {
    test("uses the phone's position when there is one", () async {
      expect(await _startLocation(_alexandria).resolve(), _alexandria);
    });

    test('falls back to Cairo when there is no position', () async {
      expect(await _startLocation(null).resolve(), AppMapConfig.fallbackCenter);
    });

    test('falls back to Cairo when reading the position fails', () async {
      final location = MapStartLocation(readPosition: ({required askPermission}) async => throw TimeoutException('no fix'));
      expect(await location.resolve(), AppMapConfig.fallbackCenter);
    });

    test('falls back to Cairo without the location plugin', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      expect(await MapStartLocation().resolve(), AppMapConfig.fallbackCenter);
    });

    test("doesn't ask for permission unless told to", () async {
      final reads = _PositionReads();
      final location = _startLocation(_alexandria, reads);
      await location.resolve();
      expect(reads.askedPermission, isFalse);
      await location.resolve(askPermission: true);
      expect(reads.askedPermission, isTrue);
    });

    test('Cairo is the fallback', () {
      expect(AppMapConfig.fallbackCenter.latitude, closeTo(30.04, .01));
      expect(AppMapConfig.fallbackCenter.longitude, closeTo(31.24, .01));
    });
  });

  group('MapCubit start position', () {
    test("no places: opens on the phone's position, without asking for permission", () async {
      final reads = _PositionReads();
      final cubit = MapCubit(_FakeMapRepository(const ApiSuccess([])), _startLocation(_alexandria, reads));
      await cubit.load();
      expect(cubit.state.status, MapStatus.empty);
      expect(cubit.state.center, _alexandria);
      expect(reads.askedPermission, isFalse);
      await cubit.close();
    });

    test('no places and no position: opens on Cairo', () async {
      final cubit = MapCubit(_FakeMapRepository(const ApiSuccess([])), _startLocation(null));
      await cubit.load();
      expect(cubit.state.status, MapStatus.empty);
      expect(cubit.state.center, AppMapConfig.fallbackCenter);
      await cubit.close();
    });

    test("with places: fits the markers and doesn't read the position", () async {
      final reads = _PositionReads();
      final cubit = MapCubit(_FakeMapRepository(const ApiSuccess([_savedPlace])), _startLocation(_alexandria, reads));
      await cubit.load();
      expect(cubit.state.status, MapStatus.loaded);
      expect(cubit.state.places, [_savedPlace]);
      expect(reads.count, 0);
      await cubit.close();
    });

    test('a failed load still fails', () async {
      final reads = _PositionReads();
      const error = ApiError(type: ApiErrorType.network, message: 'offline');
      final cubit = MapCubit(_FakeMapRepository(const ApiFailure(error)), _startLocation(_alexandria, reads));
      await cubit.load();
      expect(cubit.state.status, MapStatus.failure);
      expect(cubit.state.error, error);
      expect(reads.count, 0);
      await cubit.close();
    });
  });

  group('AppMap', () {
    Future<FlutterMap> pumpMap(WidgetTester tester, AppMap map, {Brightness brightness = Brightness.dark}) async {
      await tester.pumpWidget(MaterialApp(
        theme: ThemeData(brightness: brightness),
        home: Scaffold(body: map),
      ));
      return tester.widget<FlutterMap>(find.byType(FlutterMap));
    }

    testWidgets('draws the shared tiles, user agent and OSM credit', (tester) async {
      await pumpMap(tester, const AppMap());
      final tiles = tester.widget<TileLayer>(find.byType(TileLayer));
      expect(tiles.urlTemplate, AppMapConfig.tileUrl);
      expect(tiles.tileProvider.headers['User-Agent'], contains(AppMapConfig.userAgentPackageName));
      expect(find.text(AppMapConfig.attribution), findsOneWidget);
    });

    testWidgets('opens on Cairo at city zoom by default, north up', (tester) async {
      final map = await pumpMap(tester, const AppMap());
      expect(map.options.initialCenter, AppMapConfig.fallbackCenter);
      expect(map.options.initialZoom, AppMapConfig.initialZoom);
      expect(map.options.initialCameraFit, isNull);
      expect(map.options.interactionOptions.flags & InteractiveFlag.rotate, 0);
    });

    testWidgets('opens on the center it is given', (tester) async {
      final map = await pumpMap(tester, const AppMap(initialCenter: _alexandria));
      expect(map.options.initialCenter, _alexandria);
    });

    testWidgets('with a camera fit, the first frame is already the fitted view', (tester) async {
      // Siwa and Alexandria: far from Cairo, and too far apart for city zoom.
      final fit = CameraFit.coordinates(coordinates: const [LatLng(29.2032, 25.5195), _alexandria]);
      final map = await pumpMap(tester, AppMap(initialCameraFit: fit));
      final camera = map.options.initialCenter;
      expect(camera.latitude, inInclusiveRange(29.2, 31.3));
      expect(camera.longitude, inInclusiveRange(25.5, 29.9));
      expect(map.options.initialZoom, lessThan(AppMapConfig.initialZoom));
      expect(map.options.initialCameraFit, same(fit));
    });

    testWidgets("puts a screen's layers between the tiles and the credit", (tester) async {
      await pumpMap(tester, const AppMap(children: [MarkerLayer(markers: [])]));
      final layers = tester.widget<FlutterMap>(find.byType(FlutterMap)).children;
      expect(layers.first, isA<TileLayer>());
      expect(layers[1], isA<MarkerLayer>());
      expect(layers.last, isA<SimpleAttributionWidget>());
    });

    testWidgets('uses the Night sky background in dark mode', (tester) async {
      final map = await pumpMap(tester, const AppMap());
      expect(map.options.backgroundColor, Sky.bg);
    });

    testWidgets('uses the Day sky background in light mode', (tester) async {
      final map = await pumpMap(tester, const AppMap(), brightness: Brightness.light);
      expect(map.options.backgroundColor, Sky.dayBg);
    });

    testWidgets('draws dark blue tiles in dark mode', (tester) async {
      await pumpMap(tester, const AppMap());
      expect(tester.widget<TileLayer>(find.byType(TileLayer)).tileBuilder, nightTileBuilder);
    });

    testWidgets('draws light blue tiles in light mode', (tester) async {
      await pumpMap(tester, const AppMap(), brightness: Brightness.light);
      expect(tester.widget<TileLayer>(find.byType(TileLayer)).tileBuilder, dayTileBuilder);
    });
  });
}
