// DAW-144: saved place cover photo upload (PUT /saved-places/:id/cover).
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dawenha/core/constants/app_strings.dart';
import 'package:dawenha/core/media/picked_photo.dart';
import 'package:dawenha/core/networking/api_error.dart';
import 'package:dawenha/core/networking/api_result.dart';
import 'package:dawenha/features/memories/data/data_sources/mock_memories_remote_data_source.dart';
import 'package:dawenha/features/memories/data/repositories/memories_repository_impl.dart';
import 'package:dawenha/features/places/data/data_sources/mock_places_remote_data_source.dart';
import 'package:dawenha/features/places/data/data_sources/places_remote_data_source.dart';
import 'package:dawenha/features/places/data/models/place_dto.dart';
import 'package:dawenha/features/places/data/repositories/places_repository_impl.dart';
import 'package:dawenha/features/places/domain/entities/place.dart';
import 'package:dawenha/features/places/domain/entities/place_cover.dart';
import 'package:dawenha/features/places/domain/repositories/places_repository.dart';
import 'package:dawenha/features/places/presentation/cubit/place_cover_cubit.dart';
import 'package:dawenha/features/places/presentation/cubit/place_details_cubit.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

const _cloudinaryUrl = 'https://res.cloudinary.com/demo/image/upload/v1/dawenha/places/p-1/abc.jpg';

/// A `savedPlace` as the backend sends it (backend main, b2f9b87).
Map<String, dynamic> _savedPlaceJson({Object? coverUrl = _cloudinaryUrl, bool snakeCase = false}) => {
      'id': 'sp-1',
      'userId': 'u-1',
      'placeId': 'p-1',
      'notes': null,
      'targetDate': null,
      'status': 'visited',
      'isFavourite': false,
      'area': null,
      'coverMediaId': null,
      snakeCase ? 'cover_url' : 'coverUrl': coverUrl,
      'createdAt': '2026-12-01T10:00:00.000Z',
      'updatedAt': '2026-12-14T18:00:00.000Z',
      'firstVisit': null,
      'place': {'id': 'p-1', 'name': 'Blue Hole', 'address': 'Dahab', 'latitude': '28.5722000', 'longitude': '34.5372000'},
    };

PickedPhoto _photo({String name = 'cover.jpg', String type = 'image/jpeg', int size = 3000}) =>
    PickedPhoto(name: name, bytes: Uint8List.fromList(List<int>.generate(size, (i) => i % 251)), mimeType: type);

/// Answers every request with [respond] and keeps what was sent.
class _Adapter implements HttpClientAdapter {
  _Adapter(this.respond);

  final ResponseBody Function(int call) respond;
  final List<RequestOptions> requests = [];
  final List<String> bodies = [];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    final bytes = <int>[];
    if (requestStream != null) {
      await for (final chunk in requestStream) {
        bytes.addAll(chunk);
      }
    }
    requests.add(options);
    bodies.add(latin1.decode(bytes));
    return respond(requests.length);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(int status, Object body, {Map<String, List<String>> headers = const {}}) => ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
        ...headers,
      },
    );

ResponseBody _ok() => _json(200, {'message': 'Cover photo updated', 'data': {'savedPlace': _savedPlaceJson()}});

/// The app's Dio options, with [adapter] instead of the network.
Dio _dio(_Adapter adapter) => Dio(BaseOptions(
      baseUrl: 'https://api.test',
      contentType: Headers.jsonContentType,
      responseType: ResponseType.json,
    ))
  ..httpClientAdapter = adapter;

/// Like AuthInterceptor: on a 401, sends the same request again through a
/// second client. A multipart body can't be sent twice, so that fails.
class _ReplayOn401 extends Interceptor {
  _ReplayOn401(this._retryClient);

  final Dio _retryClient;

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    if (err.response?.statusCode != 401) return handler.next(err);
    try {
      handler.resolve(await _retryClient.fetch<dynamic>(err.requestOptions));
    } on DioException catch (retryError) {
      handler.next(retryError);
    }
  }
}

/// Returns [result] after reporting [steps]; counts uploads.
class _FakePlacesRepository implements PlacesRepository {
  ApiResult<SavedPlace> result = ApiSuccess(parseSavedPlaceJson(_savedPlaceJson()));
  List<double> steps = const [.25, .5, 1];
  final List<PickedPhoto> uploads = [];

  /// When set, the upload waits for it (to test taps during an upload).
  Completer<void>? gate;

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
  Object? error;
  Completer<PickedPhoto?>? gate;
  final List<bool> calls = [];

  @override
  Future<PickedPhoto?> pickCoverPhoto({required bool fromCamera}) async {
    calls.add(fromCamera);
    if (error != null) throw error!;
    if (gate != null) return gate!.future;
    return next;
  }
}

/// Bloc hands states to listeners asynchronously: let them arrive, then stop.
Future<void> _delivered(StreamSubscription<Object?> sub) async {
  await Future<void>.delayed(Duration.zero);
  await sub.cancel();
}

ApiError _error(int status, {Duration? retryAfter, String? message}) =>
    ApiError.fromResponse(status, {'message': message ?? 'Server said no'}, retryAfter: retryAfter);

void main() {
  group('SavedPlace coverUrl parsing', () {
    test('reads the Cloudinary URL', () {
      final saved = parseSavedPlace({'savedPlace': _savedPlaceJson()});
      expect(saved.coverUrl, _cloudinaryUrl);
      expect(saved.hasCover, isTrue);
    });

    test('no cover is null', () {
      expect(parseSavedPlaceJson(_savedPlaceJson(coverUrl: null)).coverUrl, isNull);
      expect(parseSavedPlaceJson(_savedPlaceJson()..remove('coverUrl')).coverUrl, isNull);
      expect(parseSavedPlaceJson(_savedPlaceJson(coverUrl: null)).hasCover, isFalse);
    });

    test('an empty or blank cover is treated as none', () {
      expect(parseSavedPlaceJson(_savedPlaceJson(coverUrl: '')).coverUrl, isNull);
      expect(parseSavedPlaceJson(_savedPlaceJson(coverUrl: '   ')).coverUrl, isNull);
    });

    test('snake_case cover_url is read too', () {
      expect(parseSavedPlaceJson(_savedPlaceJson(snakeCase: true)).coverUrl, _cloudinaryUrl);
    });

    test('a list page keeps each cover', () {
      final page = parseSavedPlacePage({
        'items': [_savedPlaceJson(), _savedPlaceJson(coverUrl: null)..['id'] = 'sp-2'],
        'total': 2,
        'page': 1,
        'limit': 50,
      });
      expect(page.items.map((p) => p.coverUrl), [_cloudinaryUrl, null]);
    });

    test('copyWith keeps or replaces the cover', () {
      final saved = parseSavedPlaceJson(_savedPlaceJson());
      expect(saved.copyWith(isFavourite: true).coverUrl, _cloudinaryUrl);
      expect(saved.copyWith(coverUrl: 'https://x/y.jpg').coverUrl, 'https://x/y.jpg');
    });
  });

  group('PlaceCover.validate (backend middleware/upload.ts)', () {
    test('accepts the backend image types', () {
      for (final type in ['image/jpeg', 'image/png', 'image/webp', 'image/gif', 'image/heic', 'image/heif', 'IMAGE/JPEG']) {
        expect(PlaceCover.validate(_photo(type: type)), isNull, reason: type);
      }
    });

    test('refuses other types', () {
      for (final type in ['image/bmp', 'image/svg+xml', 'application/pdf', 'video/mp4']) {
        expect(PlaceCover.validate(_photo(type: type)), PlaceCover.wrongTypeMessage, reason: type);
      }
    });

    test('5 MB is the limit', () {
      expect(PlaceCover.maxBytes, 5 * 1024 * 1024);
      expect(PlaceCover.validate(_photo(size: PlaceCover.maxBytes)), isNull);
      expect(PlaceCover.validate(_photo(size: PlaceCover.maxBytes + 1)), PlaceCover.tooBigMessage);
    });

    test('an empty file is refused', () {
      expect(PlaceCover.validate(_photo(size: 0)), PlaceCover.unreadableMessage);
    });
  });

  group('uploadCover over HTTP', () {
    test('removing sends DELETE to the same path', () async {
      final adapter = _Adapter((_) => _json(200, {'message': 'Cover photo removed', 'data': {'savedPlace': _savedPlaceJson()}}));
      final repo = PlacesRepositoryImpl(PlacesRemoteDataSourceImpl(_dio(adapter)));

      final result = await repo.removeCover('sp-1');

      expect(result, isA<ApiSuccess<SavedPlace>>());
      expect(adapter.requests.single.method, 'DELETE');
      expect(adapter.requests.single.path, '/saved-places/sp-1/cover');
    });

    test('PUTs one image in the "cover" field and reads the new coverUrl', () async {
      final adapter = _Adapter((_) => _ok());
      final progress = <double>[];
      final repo = PlacesRepositoryImpl(PlacesRemoteDataSourceImpl(_dio(adapter)));

      final result = await repo.uploadCover('sp-1', _photo(name: 'harbour.png', type: 'image/png'), onProgress: progress.add);

      expect(result, isA<ApiSuccess<SavedPlace>>());
      expect((result as ApiSuccess<SavedPlace>).data.coverUrl, _cloudinaryUrl);
      expect(adapter.requests, hasLength(1));
      final request = adapter.requests.single;
      expect(request.method, 'PUT');
      expect(request.path, '/saved-places/sp-1/cover');
      expect(request.headers[Headers.contentTypeHeader], startsWith('multipart/form-data; boundary='));
      final body = adapter.bodies.single;
      expect(body, contains('name="cover"; filename="harbour.png"'));
      expect(body.toLowerCase(), contains('content-type: image/png'));
      expect('content-disposition'.allMatches(body.toLowerCase()), hasLength(1), reason: 'only the one file is sent');
    });

    test('reports real send progress, ending at 1', () async {
      final adapter = _Adapter((_) => _ok());
      final progress = <double>[];
      await PlacesRemoteDataSourceImpl(_dio(adapter)).uploadCover('sp-1', _photo(size: 200000), onProgress: progress.add);

      expect(progress, isNotEmpty);
      expect(progress.last, 1.0);
      expect(progress.every((p) => p >= 0 && p <= 1), isTrue);
      for (var i = 1; i < progress.length; i++) {
        expect(progress[i], greaterThanOrEqualTo(progress[i - 1]));
      }
    });

    test('after a token refresh the photo is sent again with a fresh form', () async {
      final adapter = _Adapter((call) => call == 1 ? _json(401, {'message': 'Token expired'}) : _ok());
      final dio = _dio(adapter)..interceptors.add(_ReplayOn401(_dio(adapter)));

      final saved = await PlacesRemoteDataSourceImpl(dio).uploadCover('sp-1', _photo());

      expect(saved.coverUrl, _cloudinaryUrl);
      expect(adapter.requests, hasLength(2));
      expect(adapter.bodies.last, contains('name="cover"'));
    });

    test('other failures are not sent twice', () async {
      final adapter = _Adapter((_) => _json(500, {'message': 'Internal server error'}));
      final result = await PlacesRepositoryImpl(PlacesRemoteDataSourceImpl(_dio(adapter))).uploadCover('sp-1', _photo());
      expect(result, isA<ApiFailure<SavedPlace>>());
      expect(adapter.requests, hasLength(1));
    });
  });

  group('uploadCover errors become readable messages', () {
    Future<ApiError> failWith(int status, Object body, {Map<String, List<String>> headers = const {}}) async {
      final adapter = _Adapter((_) => _json(status, body, headers: headers));
      final result = await PlacesRepositoryImpl(PlacesRemoteDataSourceImpl(_dio(adapter))).uploadCover('sp-1', _photo());
      return (result as ApiFailure<SavedPlace>).error;
    }

    test('400 wrong type keeps the backend message', () async {
      final error = await failWith(400, {'message': 'Only JPEG, PNG, WebP, GIF or HEIC images are allowed'});
      expect(error.type, ApiErrorType.validation);
      expect(error.message, 'Only JPEG, PNG, WebP, GIF or HEIC images are allowed');
    });

    test('400 from Cloudinary (not a real image) keeps the backend message', () async {
      final error = await failWith(400, {'message': 'The file could not be processed as an image'});
      expect(error.message, 'The file could not be processed as an image');
    });

    test('401', () async {
      final error = await failWith(401, {'message': 'Session is no longer valid'});
      expect(error.type, ApiErrorType.unauthorized);
      expect(error.message, 'Your session has ended. Log in again to upload the cover.');
    });

    test('404 (gone, or not this user\'s place)', () async {
      final error = await failWith(404, {'message': 'Saved place not found'});
      expect(error.type, ApiErrorType.notFound);
      expect(error.message, contains("isn't in your list"));
    });

    test('413 from multer', () async {
      final error = await failWith(413, {'message': 'File too large', 'details': {'field': 'cover'}});
      expect(error.statusCode, 413);
      expect(error.message, PlaceCover.tooBigMessage);
    });

    test('501 is "coming soon"', () async {
      final error = await failWith(501, {'message': 'Not implemented yet'});
      expect(error.isNotImplemented, isTrue);
      expect(error.message, 'Cover photos are coming soon.');
    });

    test('502 Cloudinary failure', () async {
      final error = await failWith(502, {'message': 'Photo upload failed, please try again'});
      expect(error.type, ApiErrorType.server);
      expect(error.message, "The cover couldn't be uploaded. Please try again.");
    });

    test('503 busy keeps its message and Retry-After', () async {
      final error = await failWith(
        503,
        {'message': 'This item is busy right now. Please try again in a moment.'},
        headers: {
          'retry-after': ['5'],
        },
      );
      expect(error.statusCode, 503);
      expect(error.message, 'This item is busy right now. Please try again in a moment.');
      expect(error.retryAfter, const Duration(seconds: 5));
    });

    test('500 never shows the raw server error', () async {
      final error = await failWith(500, {'message': 'ER_LOCK_DEADLOCK at line 12'});
      expect(error.message, "The cover couldn't be uploaded. Please try again.");
    });

    test('no connection', () async {
      final adapter = _Adapter((_) => throw DioException(
            requestOptions: RequestOptions(path: '/saved-places/sp-1/cover'),
            type: DioExceptionType.connectionError,
          ));
      final result = await PlacesRepositoryImpl(PlacesRemoteDataSourceImpl(_dio(adapter))).uploadCover('sp-1', _photo());
      final error = (result as ApiFailure<SavedPlace>).error;
      expect(error.type, ApiErrorType.network);
      expect(error.message, AppStrings.networkError);
    });

    test('an answer without the saved place is a parsing error', () async {
      final error = await failWith(200, {'message': 'Cover photo updated', 'data': {}});
      expect(error.type, ApiErrorType.parsing);
    });
  });

  group('mock mode (USE_MOCK=true)', () {
    test('uploads in steps and changes the cover in the list and details', () async {
      final repo = PlacesRepositoryImpl(MockPlacesRemoteDataSource());
      final before = (await repo.getSavedPlace('mock-saved-2') as ApiSuccess<SavedPlace>).data;
      expect(before.coverUrl, isNull);

      final progress = <double>[];
      final result = await repo.uploadCover('mock-saved-2', _photo(), onProgress: progress.add);

      final after = (result as ApiSuccess<SavedPlace>).data;
      expect(after.coverUrl, startsWith('assets/images/'));
      expect(progress, hasLength(10));
      expect(progress.last, 1.0);
      expect((await repo.getSavedPlace('mock-saved-2') as ApiSuccess<SavedPlace>).data.coverUrl, after.coverUrl);
      final list = (await repo.getSavedPlaces() as ApiSuccess).data.items as List<SavedPlace>;
      expect(list.firstWhere((p) => p.id == 'mock-saved-2').coverUrl, after.coverUrl);
    });

    test('a second upload replaces the cover', () async {
      final repo = PlacesRepositoryImpl(MockPlacesRemoteDataSource());
      final first = (await repo.uploadCover('mock-saved-1', _photo()) as ApiSuccess<SavedPlace>).data.coverUrl;
      final second = (await repo.uploadCover('mock-saved-1', _photo()) as ApiSuccess<SavedPlace>).data.coverUrl;
      expect(second, isNot(first));
    });

    test('error files fail the way the backend does and keep the old cover', () async {
      final source = MockPlacesRemoteDataSource();
      final repo = PlacesRepositoryImpl(source);
      final before = (await repo.getSavedPlace('mock-saved-1') as ApiSuccess<SavedPlace>).data.coverUrl;

      Future<ApiError> fail(String name) async =>
          (await repo.uploadCover('mock-saved-1', _photo(name: name)) as ApiFailure<SavedPlace>).error;

      expect((await fail('fail.jpg')).type, ApiErrorType.server);
      expect((await fail('scaled_fail.jpg')).type, ApiErrorType.server, reason: 'the web renames resized photos');
      expect((await fail('offline.jpg')).type, ApiErrorType.network);
      expect((await fail('toobig.jpg')).message, PlaceCover.tooBigMessage);
      expect((await fail('cloud.jpg')).statusCode, 502);
      final busy = await fail('busy.jpg');
      expect(busy.statusCode, 503);
      expect(busy.retryAfter, const Duration(seconds: 5));

      expect((await repo.getSavedPlace('mock-saved-1') as ApiSuccess<SavedPlace>).data.coverUrl, before);
    });

    test('an unknown saved place is a 404', () async {
      final result = await PlacesRepositoryImpl(MockPlacesRemoteDataSource()).uploadCover('nope', _photo());
      expect((result as ApiFailure<SavedPlace>).error.type, ApiErrorType.notFound);
    });
  });

  group('PlaceCoverCubit', () {
    late _FakePlacesRepository repo;
    late _FakePicker picker;
    late PlaceCoverCubit cubit;

    setUp(() {
      repo = _FakePlacesRepository();
      picker = _FakePicker();
      cubit = PlaceCoverCubit(repo, 'sp-1', picker: picker);
    });

    tearDown(() => cubit.close());

    test('cancelling the picker changes nothing', () async {
      picker.next = null;
      final states = <PlaceCoverState>[];
      final sub = cubit.stream.listen(states.add);
      await cubit.pick(fromCamera: false);
      await _delivered(sub);
      expect(states, isEmpty);
      expect(cubit.state.status, CoverUploadStatus.idle);
      expect(repo.uploads, isEmpty);
    });

    test('the camera or the gallery is asked for', () async {
      await cubit.pick(fromCamera: true);
      await cubit.pick(fromCamera: false);
      expect(picker.calls, [true, false]);
    });

    test('a picked photo is previewed and not uploaded yet', () async {
      picker.next = _photo();
      await cubit.pick(fromCamera: false);
      expect(cubit.state.status, CoverUploadStatus.preview);
      expect(cubit.state.photo, picker.next);
      expect(repo.uploads, isEmpty);
    });

    test('cancel on the preview uploads nothing', () async {
      picker.next = _photo();
      await cubit.pick(fromCamera: false);
      cubit.cancelPreview();
      expect(cubit.state.status, CoverUploadStatus.idle);
      expect(cubit.state.photo, isNull);
      expect(repo.uploads, isEmpty);
    });

    test('a wrong type or too big photo is refused before uploading', () async {
      picker.next = _photo(type: 'image/bmp');
      await cubit.pick(fromCamera: false);
      expect(cubit.state.status, CoverUploadStatus.failure);
      expect(cubit.state.error!.message, PlaceCover.wrongTypeMessage);
      expect(cubit.isRetryable, isFalse);

      picker.next = _photo(size: PlaceCover.maxBytes + 1);
      await cubit.pick(fromCamera: false);
      expect(cubit.state.error!.message, PlaceCover.tooBigMessage);
      expect(repo.uploads, isEmpty);
    });

    test('a picker failure (denied permission) is explained', () async {
      picker.error = Exception('photo_access_denied');
      await cubit.pick(fromCamera: true);
      expect(cubit.state.status, CoverUploadStatus.failure);
      expect(cubit.state.error!.message, contains('camera'));
      expect(cubit.isRetryable, isFalse);
    });

    test('confirm uploads with progress, then succeeds', () async {
      picker.next = _photo();
      await cubit.pick(fromCamera: false);
      final states = <PlaceCoverState>[];
      final sub = cubit.stream.listen(states.add);
      await cubit.confirm();
      await _delivered(sub);

      expect(states.map((s) => s.status), [
        CoverUploadStatus.uploading,
        CoverUploadStatus.uploading,
        CoverUploadStatus.uploading,
        CoverUploadStatus.uploading,
        CoverUploadStatus.success,
      ]);
      expect(states.where((s) => s.isUploading).map((s) => s.progress), [0, .25, .5, 1]);
      expect(cubit.state.savedPlace!.coverUrl, _cloudinaryUrl);
      expect(repo.uploads, [picker.next]);
    });

    test('progress never goes backwards', () async {
      repo.steps = const [.4, .2, .7, .7];
      picker.next = _photo();
      await cubit.pick(fromCamera: false);
      final progress = <double>[];
      final sub = cubit.stream.where((s) => s.isUploading).listen((s) => progress.add(s.progress));
      await cubit.confirm();
      await _delivered(sub);
      expect(progress, [0, .4, .7]);
    });

    test('pressing Upload twice sends one request', () async {
      picker.next = _photo();
      await cubit.pick(fromCamera: false);
      repo.gate = Completer<void>();
      final first = cubit.confirm();
      final second = cubit.confirm();
      expect(cubit.state.isUploading, isTrue);
      repo.gate!.complete();
      await Future.wait([first, second]);
      expect(repo.uploads, hasLength(1));
    });

    test('no new pick while one is open, previewed or uploading', () async {
      picker.gate = Completer<PickedPhoto?>();
      final open = cubit.pick(fromCamera: false);
      expect(cubit.isBusy, isTrue);
      await cubit.pick(fromCamera: false);
      expect(picker.calls, hasLength(1));
      picker.gate!.complete(_photo());
      await open;
      expect(cubit.state.isPreview, isTrue);

      await cubit.pick(fromCamera: true);
      expect(picker.calls, hasLength(1));

      repo.gate = Completer<void>();
      final upload = cubit.confirm();
      await cubit.pick(fromCamera: false);
      expect(picker.calls, hasLength(1));
      repo.gate!.complete();
      await upload;
    });

    test('a failed upload keeps the old cover and can be retried with the same photo', () async {
      repo.result = ApiFailure(_error(502));
      picker.next = _photo();
      await cubit.pick(fromCamera: false);
      await cubit.confirm();

      expect(cubit.state.status, CoverUploadStatus.failure);
      expect(cubit.state.savedPlace, isNull, reason: 'nothing new to show: the old cover stays');
      expect(cubit.canRetry, isTrue);

      repo.result = ApiSuccess(parseSavedPlaceJson(_savedPlaceJson()));
      await cubit.retry();
      expect(cubit.state.status, CoverUploadStatus.success);
      expect(repo.uploads, [picker.next, picker.next]);
    });

    test('connection and server problems can be retried; refusals can\'t', () async {
      Future<bool> retryableAfter(ApiError error) async {
        final c = PlaceCoverCubit(_FakePlacesRepository()..result = ApiFailure(error), 'sp-1', picker: _FakePicker()..next = _photo());
        await c.pick(fromCamera: false);
        await c.confirm();
        final retryable = c.isRetryable;
        await c.close();
        return retryable;
      }

      expect(await retryableAfter(const ApiError(type: ApiErrorType.network, message: 'offline')), isTrue);
      expect(await retryableAfter(const ApiError(type: ApiErrorType.timeout, message: 'slow')), isTrue);
      expect(await retryableAfter(_error(500)), isTrue);
      expect(await retryableAfter(_error(502)), isTrue);
      expect(await retryableAfter(_error(503)), isTrue);
      expect(await retryableAfter(_error(400)), isFalse);
      expect(await retryableAfter(_error(401)), isFalse);
      expect(await retryableAfter(_error(404)), isFalse);
      expect(await retryableAfter(_error(413)), isFalse);
      expect(await retryableAfter(_error(501)), isFalse);
    });

    test('after a 503, "Try again" waits for Retry-After', () async {
      repo.result = ApiFailure(_error(503, retryAfter: const Duration(milliseconds: 80)));
      picker.next = _photo();
      await cubit.pick(fromCamera: false);
      await cubit.confirm();

      expect(cubit.state.waitingToRetry, isTrue);
      expect(cubit.isRetryable, isTrue);
      expect(cubit.canRetry, isFalse);
      await cubit.retry();
      expect(repo.uploads, hasLength(1), reason: 'too early');

      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(cubit.state.waitingToRetry, isFalse);
      expect(cubit.canRetry, isTrue);
      repo.result = ApiSuccess(parseSavedPlaceJson(_savedPlaceJson()));
      await cubit.retry();
      expect(repo.uploads, hasLength(2));
      expect(cubit.state.status, CoverUploadStatus.success);
    });

    test('a very long Retry-After is capped', () async {
      repo.result = ApiFailure(_error(503, retryAfter: const Duration(hours: 1)));
      picker.next = _photo();
      await cubit.pick(fromCamera: false);
      await cubit.confirm();
      expect(cubit.state.waitingToRetry, isTrue);
      expect(PlaceCoverCubit.maxRetryWait, const Duration(seconds: 30));
    });

    test('501 is reported as not available yet', () async {
      repo.result = ApiFailure(_error(501));
      picker.next = _photo();
      await cubit.pick(fromCamera: false);
      await cubit.confirm();
      expect(cubit.state.error!.isNotImplemented, isTrue);
      expect(cubit.isRetryable, isFalse);
    });

    test('Dismiss clears the error', () async {
      repo.result = ApiFailure(_error(500));
      picker.next = _photo();
      await cubit.pick(fromCamera: false);
      await cubit.confirm();
      cubit.clearError();
      expect(cubit.state.status, CoverUploadStatus.idle);
      expect(cubit.state.error, isNull);
    });

    test('closing during an upload is safe', () async {
      picker.next = _photo();
      await cubit.pick(fromCamera: false);
      repo.gate = Completer<void>();
      final upload = cubit.confirm();
      await cubit.close();
      repo.gate!.complete();
      await upload;
      expect(cubit.isClosed, isTrue);
    });
  });

  group('PlaceDetailsCubit.coverUpdated', () {
    test('shows the new cover and keeps the loaded memories', () async {
      final places = PlacesRepositoryImpl(MockPlacesRemoteDataSource());
      final cubit = PlaceDetailsCubit(places, MemoriesRepositoryImpl(MockMemoriesRemoteDataSource()), 'mock-saved-1');
      await cubit.load();
      final loaded = cubit.state as PlaceDetailsLoaded;
      final updated = loaded.savedPlace.copyWith(coverUrl: _cloudinaryUrl);

      cubit.coverUpdated(updated);

      final after = cubit.state as PlaceDetailsLoaded;
      expect(after.savedPlace.coverUrl, _cloudinaryUrl);
      expect(after.savedPlace.notes, loaded.savedPlace.notes);
      expect(after.memories, same(loaded.memories));
      expect(after.memoryCount, loaded.memoryCount);
      await cubit.close();
    });

    test('ignores another place', () async {
      final cubit = PlaceDetailsCubit(
        PlacesRepositoryImpl(MockPlacesRemoteDataSource()),
        MemoriesRepositoryImpl(MockMemoriesRemoteDataSource()),
        'mock-saved-1',
      );
      await cubit.load();
      final before = (cubit.state as PlaceDetailsLoaded).savedPlace.coverUrl;
      cubit.coverUpdated(parseSavedPlaceJson(_savedPlaceJson())); // id sp-1
      expect((cubit.state as PlaceDetailsLoaded).savedPlace.coverUrl, before);
      await cubit.close();
    });
  });
}
