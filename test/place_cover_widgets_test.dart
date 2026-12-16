// DAW-144: the cover tile, source sheet, preview and upload status on
// Place details.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dawenha/core/di/injection.dart';
import 'package:dawenha/core/media/picked_photo.dart';
import 'package:dawenha/core/networking/api_error.dart';
import 'package:dawenha/core/networking/api_result.dart';
import 'package:dawenha/core/sky/sky_widgets.dart';
import 'package:dawenha/features/memories/data/data_sources/mock_memories_remote_data_source.dart';
import 'package:dawenha/features/memories/data/repositories/memories_repository_impl.dart';
import 'package:dawenha/features/memories/domain/repositories/memories_repository.dart';
import 'package:dawenha/features/places/data/data_sources/mock_places_remote_data_source.dart';
import 'package:dawenha/features/places/data/repositories/places_repository_impl.dart';
import 'package:dawenha/features/places/domain/entities/place.dart';
import 'package:dawenha/features/places/domain/repositories/places_repository.dart';
import 'package:dawenha/features/places/presentation/cubit/place_cover_cubit.dart';
import 'package:dawenha/features/places/presentation/cubit/place_details_cubit.dart';
import 'package:dawenha/features/places/presentation/screens/place_details_screen.dart';
import 'package:dawenha/features/places/presentation/widgets/place_cover.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

/// A real 1×1 PNG, so Image.memory can decode it.
final Uint8List _png = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=');

PickedPhoto _photo({String name = 'cover.png'}) => PickedPhoto(name: name, bytes: _png, mimeType: 'image/png');

const _asset = 'assets/images/sample_memory_1.jpeg';

SavedPlace _saved(String? coverUrl) => SavedPlace(
      id: 'sp-1',
      place: const Place(id: 'p-1', name: 'Blue Hole', latitude: 28.57, longitude: 34.53),
      status: PlaceStatus.visited,
      coverUrl: coverUrl,
    );

class _FakePlacesRepository implements PlacesRepository {
  ApiResult<SavedPlace> result = ApiSuccess(_saved(_asset));
  List<double> steps = const [.4];
  Completer<void>? gate;
  final List<PickedPhoto> uploads = [];

  @override
  Future<ApiResult<SavedPlace>> uploadCover(String savedPlaceId, PickedPhoto photo,
      {void Function(double progress)? onProgress}) async {
    uploads.add(photo);
    for (final step in steps) {
      onProgress?.call(step);
    }
    await gate?.future;
    return result;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _FakePicker extends PhotoPicker {
  PickedPhoto? next;
  final List<bool> calls = [];

  @override
  Future<PickedPhoto?> pickCoverPhoto({required bool fromCamera}) async {
    calls.add(fromCamera);
    return next;
  }
}

ApiError _error(int status, {Duration? retryAfter}) =>
    ApiError.fromResponse(status, {'message': 'The server said no.'}, retryAfter: retryAfter);

void main() {
  // Tests have no internet: use the platform font instead of downloading.
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  late _FakePlacesRepository repo;
  late _FakePicker picker;
  late PlaceCoverCubit cubit;

  setUp(() {
    repo = _FakePlacesRepository();
    picker = _FakePicker();
    cubit = PlaceCoverCubit(repo, 'sp-1', picker: picker);
  });

  tearDown(() => cubit.close());

  Future<void> pumpTile(WidgetTester tester, {String? coverUrl, Brightness brightness = Brightness.dark}) async {
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(brightness: brightness),
      home: Scaffold(
        body: BlocProvider.value(
          value: cubit,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PlaceCoverTile(coverUrl: coverUrl),
                const PlaceCoverStatus(),
                Builder(
                  builder: (context) => TextButton(
                    onPressed: () => changePlaceCover(context, cameraAvailable: false),
                    child: const Text('no camera'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ));
  }

  /// Picks [photo] and leaves the cubit uploading until [repo.gate] completes.
  Future<void> startUpload(WidgetTester tester) async {
    repo.gate = Completer<void>();
    cubit.choose(_photo());
    unawaited(cubit.confirm());
    await tester.pump();
  }

  Future<void> failWith(WidgetTester tester, ApiError error) async {
    repo.result = ApiFailure(error);
    cubit.choose(_photo());
    await cubit.confirm();
    await tester.pumpAndSettle();
  }

  group('cover tile', () {
    for (final brightness in Brightness.values) {
      testWidgets('no cover shows the empty placeholder (${brightness.name})', (tester) async {
        final semantics = tester.ensureSemantics();
        await pumpTile(tester, brightness: brightness);
        expect(find.text('+'), findsOneWidget);
        expect(find.text('COVER'), findsOneWidget);
        expect(find.bySemanticsLabel('Add a cover photo'), findsOneWidget);
        expect(find.byType(Image), findsNothing);
        semantics.dispose();
      });
    }

    testWidgets('a cover shows the photo and offers to change it', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpTile(tester, coverUrl: _asset);
      expect(find.byType(Image), findsOneWidget);
      expect(find.text('EDIT'), findsOneWidget);
      expect(find.text('COVER'), findsNothing);
      expect(find.bySemanticsLabel('Change or remove the cover photo'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('a cover that fails to load shows the placeholder, not an error', (tester) async {
      await pumpTile(tester, coverUrl: 'assets/images/missing_cover.jpeg');
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
      expect(find.text('COVER'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a broken network cover shows the placeholder', (tester) async {
      await pumpTile(tester, coverUrl: 'https://res.cloudinary.com/demo/image/upload/gone.jpg');
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pump();
      expect(find.text('COVER'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('while uploading it shows the photo and progress, and taps do nothing', (tester) async {
      await pumpTile(tester, coverUrl: _asset);
      await startUpload(tester);

      expect(find.text('40%'), findsOneWidget);
      expect(find.text('Uploading cover… 40%'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(find.text('EDIT'), findsNothing);

      await tester.tap(find.byType(PlaceCoverTile));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Choose from your photos'), findsNothing);

      repo.gate!.complete();
      await tester.pump();
      expect(repo.uploads, hasLength(1));
    });
  });

  group('choosing, previewing and uploading', () {
    testWidgets('gallery or camera; Cancel on the preview uploads nothing and keeps the cover', (tester) async {
      picker.next = _photo();
      await pumpTile(tester, coverUrl: _asset);

      await tester.tap(find.byType(PlaceCoverTile));
      await tester.pumpAndSettle();
      expect(find.text('◫  Choose from your photos'), findsOneWidget);
      expect(find.text('◉  Take a photo'), findsOneWidget);

      await tester.tap(find.text('◫  Choose from your photos'));
      await tester.pumpAndSettle();
      expect(picker.calls, [false]);
      expect(find.text('New cover'), findsOneWidget);
      expect(find.bySemanticsLabel('Preview of the new cover photo'), findsOneWidget);
      expect(repo.uploads, isEmpty, reason: 'nothing is sent before confirming');

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('New cover'), findsNothing);
      expect(cubit.state.status, CoverUploadStatus.idle);
      expect(repo.uploads, isEmpty);
      expect(find.text('EDIT'), findsOneWidget, reason: 'the old cover is still there');

      // Straight after Cancel the tile works again.
      await tester.tap(find.byType(PlaceCoverTile));
      await tester.pumpAndSettle();
      expect(find.text('◫  Choose from your photos'), findsOneWidget);
    });

    testWidgets('dismissing the source sheet changes nothing', (tester) async {
      await pumpTile(tester);
      await tester.tap(find.byType(PlaceCoverTile));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 10)); // the barrier
      await tester.pumpAndSettle();
      expect(picker.calls, isEmpty);
      expect(cubit.state.status, CoverUploadStatus.idle);
    });

    testWidgets('Take a photo opens the camera', (tester) async {
      await pumpTile(tester);
      await tester.tap(find.byType(PlaceCoverTile));
      await tester.pumpAndSettle();
      await tester.tap(find.text('◉  Take a photo'));
      await tester.pumpAndSettle();
      expect(picker.calls, [true]);
    });

    testWidgets('Upload cover sends it and says so', (tester) async {
      picker.next = _photo();
      await pumpTile(tester);
      await tester.tap(find.byType(PlaceCoverTile));
      await tester.pumpAndSettle();
      await tester.tap(find.text('◫  Choose from your photos'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Upload cover'));
      await tester.pumpAndSettle();
      expect(repo.uploads, hasLength(1));
      expect(cubit.state.status, CoverUploadStatus.success);
      expect(find.text('Cover photo updated.'), findsOneWidget);
    });

    testWidgets('without a camera (a computer\'s browser) it goes straight to the photos', (tester) async {
      picker.next = _photo();
      await pumpTile(tester);
      await tester.tap(find.text('no camera'));
      await tester.pumpAndSettle();
      expect(find.text('◉  Take a photo'), findsNothing);
      expect(picker.calls, [false]);
      expect(find.text('New cover'), findsOneWidget);
    });

    testWidgets('CoverPreviewSheet buttons', (tester) async {
      var cancelled = 0, uploaded = 0;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: CoverPreviewSheet(bytes: _png, onCancel: () => cancelled++, onUpload: () => uploaded++),
        ),
      ));
      await tester.tap(find.text('Cancel'));
      await tester.tap(find.text('Upload cover'));
      expect((cancelled, uploaded), (1, 1));
    });
  });

  group('upload status', () {
    testWidgets('a failure shows the message with Try again, which resends', (tester) async {
      await pumpTile(tester, coverUrl: _asset);
      await failWith(tester, _error(502));

      expect(find.byType(SkyErrorNote), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      expect(find.text('Dismiss'), findsOneWidget);
      expect(find.text('EDIT'), findsOneWidget, reason: 'the old cover stays');

      repo.result = ApiSuccess(_saved(_asset));
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(repo.uploads, hasLength(2));
      expect(find.byType(SkyErrorNote), findsNothing);
    });

    testWidgets('a refusal offers no Try again; Dismiss clears it', (tester) async {
      await pumpTile(tester);
      await failWith(tester, _error(404));
      expect(find.text('The server said no.'), findsOneWidget);
      expect(find.text('Try again'), findsNothing);

      await tester.tap(find.text('Dismiss'));
      await tester.pumpAndSettle();
      expect(find.text('The server said no.'), findsNothing);
    });

    testWidgets('after a 503, Try again waits for Retry-After', (tester) async {
      await pumpTile(tester);
      await failWith(tester, _error(503, retryAfter: const Duration(seconds: 5)));
      expect(find.text('Try again in a moment'), findsOneWidget);
      expect(find.text('Try again'), findsNothing);

      await tester.tap(find.text('Try again in a moment'));
      await tester.pump();
      expect(repo.uploads, hasLength(1));

      await tester.pump(const Duration(seconds: 5));
      expect(find.text('Try again'), findsOneWidget);
    });

    testWidgets('501 shows the coming-soon note', (tester) async {
      await pumpTile(tester);
      await failWith(tester, _error(501));
      expect(find.byType(SkyComingSoon), findsOneWidget);
      expect(find.byType(SkyErrorNote), findsNothing);
      expect(find.text('Try again'), findsNothing);
    });
  });

  group('Place details screen', () {
    setUp(() {
      getIt
        ..registerSingleton<PlacesRepository>(PlacesRepositoryImpl(MockPlacesRemoteDataSource()))
        ..registerSingleton<MemoriesRepository>(MemoriesRepositoryImpl(MockMemoriesRemoteDataSource()));
    });

    tearDown(() => getIt.reset());

    /// The Sky background animates forever, so pumpAndSettle never returns.
    Future<void> settle(WidgetTester tester, [int ms = 1500]) async {
      for (var t = 0; t < ms; t += 50) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    testWidgets('a new cover shows straight away after the upload', (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const MaterialApp(home: PlaceDetailsScreen(placeId: 'mock-saved-2')));
      await settle(tester);
      expect(find.byType(PlaceCoverTile), findsOneWidget);
      expect(find.text('COVER'), findsOneWidget, reason: 'mock-saved-2 has no cover yet');

      final tileContext = tester.element(find.byType(PlaceCoverTile));
      final coverCubit = tileContext.read<PlaceCoverCubit>();
      coverCubit.choose(_photo());
      unawaited(coverCubit.confirm());
      await settle(tester, 2000); // the mock uploads in 10 steps of 120 ms

      expect(coverCubit.state.status, CoverUploadStatus.success);
      final details = tileContext.read<PlaceDetailsCubit>().state as PlaceDetailsLoaded;
      expect(details.savedPlace.coverUrl, startsWith('assets/images/'));
      expect(find.text('COVER'), findsNothing);
      expect(find.text('EDIT'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Leave nothing running: the screen's own timers stop with it.
      await tester.pumpWidget(const SizedBox());
      await settle(tester, 500);
    });

    testWidgets('the cover can be removed after a confirmation', (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      // The test font is much wider than the app's, so mock-saved-1's long
      // header text overflows here (only here). Other errors still fail.
      final previous = FlutterError.onError;
      FlutterError.onError = (details) {
        if (details.exceptionAsString().contains('overflowed')) return;
        previous?.call(details);
      };
      addTearDown(() => FlutterError.onError = previous);
      await tester.pumpWidget(const MaterialApp(home: PlaceDetailsScreen(placeId: 'mock-saved-1')));
      await settle(tester);
      expect(find.text('EDIT'), findsOneWidget, reason: 'mock-saved-1 has a cover');

      await tester.tap(find.byTooltip('Change or remove the cover photo'));
      await settle(tester, 600);
      await tester.tap(find.text('Remove cover photo'));
      await settle(tester, 600);
      expect(find.text('Remove the cover?'), findsOneWidget);

      // "Keep it" changes nothing.
      await tester.tap(find.text('Keep it'));
      await settle(tester, 600);
      expect(find.text('EDIT'), findsOneWidget);

      await tester.tap(find.byTooltip('Change or remove the cover photo'));
      await settle(tester, 600);
      await tester.tap(find.text('Remove cover photo'));
      await settle(tester, 600);
      await tester.tap(find.text('Remove'));
      await settle(tester);

      final tileContext = tester.element(find.byType(PlaceCoverTile));
      expect(tileContext.read<PlaceCoverCubit>().state.status, CoverUploadStatus.removed);
      final details = tileContext.read<PlaceDetailsCubit>().state as PlaceDetailsLoaded;
      expect(details.savedPlace.coverUrl, isNull);
      expect(find.text('COVER'), findsOneWidget);
      expect(find.text('EDIT'), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      await settle(tester, 500);
    });
  });
}
