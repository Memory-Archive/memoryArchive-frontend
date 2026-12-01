import 'package:dio/dio.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/networking/json_helpers.dart';
import '../../../../core/networking/mock_http_error.dart';
import '../../../../core/networking/paged.dart';
import '../../../auth/data/models/user_dto.dart';

/// `/users/me` routes. GET and PATCH are built on the backend; changing the
/// password answers 501 for now.
abstract interface class ProfileRemoteDataSource {
  Future<UserDto> getMe();

  Future<UserDto> updateMe(Map<String, dynamic> changes);

  Future<void> changePassword(String currentPassword, String newPassword);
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
    );
    return _edited!;
  }

  @override
  Future<void> changePassword(String currentPassword, String newPassword) async {
    await mockDelay();
    throw mockHttpError(ApiEndpoints.myPassword, 501, {'message': 'Not implemented'});
  }
}
