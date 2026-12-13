import '../../../../core/media/picked_photo.dart';
import '../../../../core/networking/api_result.dart';
import '../../../../core/session/app_user.dart';

abstract interface class ProfileRepository {
  /// `GET /users/me`. Also saves the fresh user on the device.
  Future<ApiResult<AppUser>> getMe();

  /// `PATCH /users/me`. Sends only the fields that changed. A 409 means the
  /// username is taken. Saves the updated user on the device.
  Future<ApiResult<AppUser>> updateMe({String? username, String? displayName, String? bio});

  /// `PATCH /users/me/password` (501 on the backend for now). On success the
  /// backend logs out the user's other devices.
  Future<ApiResult<bool>> changePassword({required String currentPassword, required String newPassword});

  /// `PUT /users/me/photo`. Uploads the new profile photo and saves the
  /// updated user (with `photoUrl`) on the device. [onProgress] gets 0 to 1.
  Future<ApiResult<AppUser>> uploadPhoto(PickedPhoto photo, {void Function(double progress)? onProgress});
}
