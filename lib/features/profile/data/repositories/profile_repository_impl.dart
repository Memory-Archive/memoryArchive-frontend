import '../../../../core/networking/api_error.dart';
import '../../../../core/networking/api_result.dart';
import '../../../../core/networking/safe_api_call.dart';
import '../../../../core/session/app_user.dart';
import '../../../auth/domain/repositories/auth_repository.dart';
import '../../domain/repositories/profile_repository.dart';
import '../data_sources/profile_remote_data_source.dart';

class ProfileRepositoryImpl implements ProfileRepository {
  ProfileRepositoryImpl(this._remote, this._auth);

  final ProfileRemoteDataSource _remote;
  final AuthRepository _auth;

  @override
  Future<ApiResult<AppUser>> getMe() async {
    final result = await safeApiCall(() async => (await _remote.getMe()).toEntity());
    if (result case ApiSuccess(:final data)) await _auth.saveUser(data);
    return result;
  }

  @override
  Future<ApiResult<AppUser>> updateMe({String? username, String? displayName, String? bio}) async {
    final changes = <String, dynamic>{
      if (username != null) 'username': username.trim(),
      // An empty display name or bio is sent as null, which clears it.
      if (displayName != null) 'displayName': displayName.trim().isEmpty ? null : displayName.trim(),
      if (bio != null) 'bio': bio.trim().isEmpty ? null : bio.trim(),
    };
    final result = await safeApiCall(() async => (await _remote.updateMe(changes)).toEntity());
    switch (result) {
      case ApiSuccess(:final data):
        await _auth.saveUser(data);
        return result;
      case ApiFailure(:final error):
        // 409 "Username is already taken" comes without `details`.
        if (error.type == ApiErrorType.conflict && error.fieldErrors.isEmpty) {
          return ApiFailure(error.copyWith(fieldErrors: {'username': 'This username is already taken'}));
        }
        return result;
    }
  }

  @override
  Future<ApiResult<bool>> changePassword({required String currentPassword, required String newPassword}) async {
    final result = await safeApiCall(() async {
      await _remote.changePassword(currentPassword, newPassword);
      return true;
    });
    if (result case ApiFailure(:final error) when error.type == ApiErrorType.unauthorized) {
      // The access token is refreshed automatically, so a 401 that gets here
      // means the current password was wrong.
      return ApiFailure(error.copyWith(
        message: 'Your current password is incorrect.',
        fieldErrors: {'currentPassword': 'Your current password is incorrect'},
      ));
    }
    return result;
  }
}
