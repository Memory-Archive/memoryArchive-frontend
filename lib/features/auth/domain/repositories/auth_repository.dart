import '../../../../core/networking/api_result.dart';
import '../../../../core/session/app_user.dart';

/// Account actions. Every method updates [SessionManager] itself, so the
/// router reacts and screens never navigate after log in or log out.
abstract interface class AuthRepository {
  /// `POST /auth/login`. Saves the tokens and the user, then marks the
  /// session as logged in.
  Future<ApiResult<AppUser>> login({required String email, required String password});

  /// `POST /auth/signup`, then logs in with the same email and password.
  /// The backend's signup returns the new user without tokens, so this second
  /// call is what actually signs the user in.
  Future<ApiResult<AppUser>> register({
    required String username,
    required String email,
    required String password,
  });

  /// `POST /auth/forgot-password`. Succeeds the same way whether or not the
  /// email has an account. A backend without password reset answers 501;
  /// the failure's `isNotImplemented` is true.
  Future<ApiResult<bool>> forgotPassword(String email);

  /// `POST /auth/reset-password`. Doesn't log in: the backend returns no
  /// tokens and signs the account out on every device, so a logged-in
  /// session on this device ends too.
  ///
  /// When the link can't be used (expired, already used, replaced by a newer
  /// one, or unknown), the failure has a field error under `token`. The
  /// backend uses one message for all of these, so they can't be told apart.
  Future<ApiResult<bool>> resetPassword({required String token, required String password});

  /// Called once by the splash screen. If a refresh token is saved,
  /// `POST /auth/refresh` gets new tokens and the user goes straight to Home.
  Future<void> restoreSession();

  /// `POST /auth/logout`, then clears everything on the device. Always
  /// succeeds locally, even if the server can't be reached.
  Future<void> logout();

  /// Saves a changed user (after Edit profile or `GET /users/me`) on the
  /// device and in the session, so every screen shows the new name.
  Future<void> saveUser(AppUser user);
}
