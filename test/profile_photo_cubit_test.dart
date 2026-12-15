import 'dart:typed_data';

import 'package:dawenha/core/media/picked_photo.dart';
import 'package:dawenha/core/networking/api_error.dart';
import 'package:dawenha/core/networking/api_result.dart';
import 'package:dawenha/core/session/app_user.dart';
import 'package:dawenha/features/profile/domain/repositories/profile_repository.dart';
import 'package:dawenha/features/profile/presentation/cubit/profile_photo_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

/// Returns [result] and reports the progress steps in [steps].
class _FakeProfileRepository implements ProfileRepository {
  ApiResult<AppUser> result = const ApiSuccess(AppUser(
    id: 'u1',
    username: 'sara.h',
    email: 'sara@example.com',
    photoUrl: '/uploads/users/u1.jpg',
  ));
  List<double> steps = const [.5, 1];
  final List<PickedPhoto> uploads = [];

  @override
  Future<ApiResult<AppUser>> uploadPhoto(PickedPhoto photo, {void Function(double progress)? onProgress}) async {
    uploads.add(photo);
    for (final step in steps) {
      onProgress?.call(step);
    }
    return result;
  }

  @override
  Future<ApiResult<AppUser>> getMe() => throw UnimplementedError();

  @override
  Future<ApiResult<AppUser>> updateMe({String? username, String? displayName, String? bio}) =>
      throw UnimplementedError();

  @override
  Future<ApiResult<bool>> changePassword({required String currentPassword, required String newPassword}) =>
      throw UnimplementedError();

  @override
  Future<ApiResult<bool>> deleteAccount({required String password}) => throw UnimplementedError();
}

class _FakePicker extends PhotoPicker {
  PickedPhoto? next;
  Object? error;
  final List<bool> calls = [];

  @override
  Future<PickedPhoto?> pickProfilePhoto({required bool fromCamera}) async {
    calls.add(fromCamera);
    if (error != null) throw error!;
    return next;
  }
}

PickedPhoto _photo({String type = 'image/jpeg', int size = 1000}) =>
    PickedPhoto(name: 'me.jpg', bytes: Uint8List(size), mimeType: type);

void main() {
  late _FakeProfileRepository repository;
  late _FakePicker picker;
  late ProfilePhotoCubit cubit;

  setUp(() {
    repository = _FakeProfileRepository();
    picker = _FakePicker();
    cubit = ProfilePhotoCubit(repository, picker: picker, photoUrl: '/uploads/old.jpg');
  });

  tearDown(() => cubit.close());

  Future<List<ProfilePhotoState>> run(Future<void> Function() action) async {
    final states = <ProfilePhotoState>[];
    final subscription = cubit.stream.listen(states.add);
    await action();
    await Future<void>.delayed(Duration.zero);
    await subscription.cancel();
    return states;
  }

  test('starts idle with the saved photo', () {
    expect(cubit.state.status, PhotoUploadStatus.idle);
    expect(cubit.state.photoUrl, '/uploads/old.jpg');
    expect(cubit.state.preview, isNull);
  });

  test('pick from gallery: preview, progress, then the new photo', () async {
    picker.next = _photo();
    final states = await run(() => cubit.pick(fromCamera: false));

    expect(picker.calls, [false]);
    expect(states.map((s) => s.status), [
      PhotoUploadStatus.uploading,
      PhotoUploadStatus.uploading,
      PhotoUploadStatus.uploading,
      PhotoUploadStatus.success,
    ]);
    expect(states.first.preview, isNotNull, reason: 'the picked photo shows right away');
    expect(states.map((s) => s.progress).take(3), [0, .5, 1]);
    expect(cubit.state.photoUrl, '/uploads/users/u1.jpg');
    expect(cubit.state.preview, isNotNull);
    expect(repository.uploads, hasLength(1));
  });

  test('take a photo uses the camera', () async {
    picker.next = _photo();
    await cubit.pick(fromCamera: true);
    expect(picker.calls, [true]);
  });

  test('cancelling the picker does nothing', () async {
    final states = await run(() => cubit.pick(fromCamera: false));
    expect(states, isEmpty);
    expect(repository.uploads, isEmpty);
  });

  test('a denied permission shows an error and nothing to retry', () async {
    picker.error = Exception('photo_access_denied');
    await cubit.pick(fromCamera: true);
    expect(cubit.state.status, PhotoUploadStatus.failure);
    expect(cubit.state.error?.message, contains('camera'));
    expect(cubit.canRetry, isFalse);
  });

  test('a file that is too big is not uploaded', () async {
    await cubit.upload(_photo(size: ProfilePhotoCubit.maxBytes + 1));
    expect(cubit.state.status, PhotoUploadStatus.failure);
    expect(cubit.state.error?.type, ApiErrorType.validation);
    expect(cubit.state.error?.message, contains('5 MB'));
    expect(repository.uploads, isEmpty);
  });

  test('a GIF is not uploaded', () async {
    await cubit.upload(_photo(type: 'image/gif'));
    expect(cubit.state.error?.message, contains('JPG, PNG or WebP'));
    expect(repository.uploads, isEmpty);
  });

  test('a server error keeps the old photo and allows retry', () async {
    repository.result = ApiFailure(ApiError.fromResponse(500, {'message': 'boom'}));
    await cubit.upload(_photo());

    expect(cubit.state.status, PhotoUploadStatus.failure);
    expect(cubit.state.photoUrl, '/uploads/old.jpg');
    expect(cubit.state.preview, isNull, reason: 'the failed photo is not shown as if saved');
    expect(cubit.canRetry, isTrue);

    repository.result = const ApiSuccess(AppUser(id: 'u1', username: 'sara.h', email: 's@e.com', photoUrl: '/uploads/new.jpg'));
    await cubit.retry();
    expect(cubit.state.status, PhotoUploadStatus.success);
    expect(cubit.state.photoUrl, '/uploads/new.jpg');
    expect(repository.uploads, hasLength(2));
  });

  test('clearError goes back to idle', () async {
    await cubit.upload(_photo(type: 'image/gif'));
    cubit.clearError();
    expect(cubit.state.status, PhotoUploadStatus.idle);
    expect(cubit.state.error, isNull);
  });
}
