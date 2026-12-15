import 'package:dio/dio.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/media/picked_photo.dart';
import '../../../../core/networking/json_helpers.dart';
import '../../../../core/networking/mock_http_error.dart';
import '../../../../core/networking/paged.dart';
import '../../../auth/data/models/user_dto.dart';

/// `/users/me` routes: profile, password, photo and deleting the account.
abstract interface class ProfileRemoteDataSource {
  Future<UserDto> getMe();

  Future<UserDto> updateMe(Map<String, dynamic> changes);

  Future<void> changePassword(String currentPassword, String newPassword);

  /// `DELETE /users/me` with `{ password }`. The backend checks the password
  /// (401 if wrong), deletes the account and logs out every device.
  Future<void> deleteAccount(String password);

  /// `PUT /users/me/photo`, multipart, file in the field `photo`.
  /// [onProgress] gets 0 to 1 while the file is sent.
  Future<UserDto> uploadPhoto(PickedPhoto photo, {void Function(double progress)? onProgress});
}

class ProfileRemoteDataSourceImpl implements ProfileRemoteDataSource {
  ProfileRemoteDataSourceImpl(this._dio);

  final Dio _dio;

  /// Response: `{ data: { user, counts: { friends, pendingFriendRequests } } }`.
  @override
  Future<UserDto> getMe() async {
    final response = await _dio.get<dynamic>(ApiEndpoints.me);
    return UserDto.fromJson(unwrapObject(unwrapData(response.data), 'user', 'me'));
  }

  /// Response: `{ message: "Profile updated", data: { user } }`.
  @override
  Future<UserDto> updateMe(Map<String, dynamic> changes) async {
    final response = await _dio.patch<dynamic>(ApiEndpoints.me, data: changes);
    return UserDto.fromJson(unwrapObject(unwrapData(response.data), 'user', 'me'));
  }

  @override
  Future<void> changePassword(String currentPassword, String newPassword) => _dio.patch<dynamic>(
        ApiEndpoints.myPassword,
        data: {'currentPassword': currentPassword, 'newPassword': newPassword},
      );

  @override
  Future<void> deleteAccount(String password) => _dio.delete<dynamic>(ApiEndpoints.me, data: {'password': password});

  /// Response: `{ message: "Profile photo updated", data: { user } }`.
  @override
  Future<UserDto> uploadPhoto(PickedPhoto photo, {void Function(double progress)? onProgress}) async {
    final form = FormData.fromMap({
      ApiEndpoints.profilePhotoField: MultipartFile.fromBytes(
        photo.bytes,
        filename: photo.name,
        contentType: DioMediaType.parse(photo.mimeType),
      ),
    });
    final response = await _dio.put<dynamic>(
      ApiEndpoints.myPhoto,
      data: form,
      onSendProgress: (sent, total) {
        if (onProgress != null && total > 0) onProgress((sent / total).clamp(0.0, 1.0));
      },
    );
    return UserDto.fromJson(unwrapObject(unwrapData(response.data), 'user', 'me'));
  }
}

/// For `USE_MOCK=true`.
class MockProfileRemoteDataSource implements ProfileRemoteDataSource {
  MockProfileRemoteDataSource(this._current);

  /// Returns the logged-in user (from the session).
  final UserDto Function() _current;
  UserDto? _edited;

  @override
  Future<UserDto> getMe() async {
    await mockDelay(300);
    return _edited ?? _current();
  }

  @override
  Future<UserDto> updateMe(Map<String, dynamic> changes) async {
    await mockDelay();
    final user = _edited ?? _current();
    if ((changes['username'] as String?)?.toLowerCase() == 'taken') {
      throw mockHttpError(ApiEndpoints.me, 409, {'message': 'Username is already taken'});
    }
    _edited = UserDto(
      id: user.id,
      username: changes.containsKey('username') ? changes['username'] as String : user.username,
      email: user.email,
      displayName: changes.containsKey('displayName') ? changes['displayName'] as String? : user.displayName,
      bio: changes.containsKey('bio') ? changes['bio'] as String? : user.bio,
      photoUrl: user.photoUrl,
    );
    return _edited!;
  }

  /// Pretends to upload in 10 steps. A file named `fail...` gives a 500, so
  /// the error state can be tried without a backend.
  @override
  Future<UserDto> uploadPhoto(PickedPhoto photo, {void Function(double progress)? onProgress}) async {
    for (var step = 1; step <= 10; step++) {
      await mockDelay(120);
      onProgress?.call(step / 10);
    }
    if (photo.name.toLowerCase().startsWith('fail')) {
      throw mockHttpError(ApiEndpoints.myPhoto, 500, {'message': 'Upload failed'});
    }
    final user = _edited ?? _current();
    _edited = UserDto(
      id: user.id,
      username: user.username,
      email: user.email,
      displayName: user.displayName,
      bio: user.bio,
      // The mock can't serve the file, so it points at a bundled photo.
      photoUrl: 'assets/images/sample_memory_1.jpeg',
    );
    return _edited!;
  }

  @override
  Future<void> changePassword(String currentPassword, String newPassword) async {
    await mockDelay();
    if (currentPassword == 'wrong') {
      throw mockHttpError(ApiEndpoints.myPassword, 401, {'message': 'Current password is incorrect'});
    }
  }

  /// Any password works except `wrong` (401, like a wrong password).
  @override
  Future<void> deleteAccount(String password) async {
    await mockDelay();
    if (password == 'wrong') throw mockHttpError(ApiEndpoints.me, 401, {'message': 'Password is incorrect'});
  }
}
