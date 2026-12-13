import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/networking/mock_http_error.dart';
import '../../../../core/networking/token_pair.dart';
import '../models/login_response_dto.dart';
import '../models/user_dto.dart';
import 'auth_remote_data_source.dart';

/// Fake backend for `--dart-define=USE_MOCK=true`. Behaves like the real
/// one, including its error bodies:
/// * any email and password log in, except `wrong@example.com` (401);
/// * signing up with `taken@example.com` returns 409 with a field error;
/// * forgot password succeeds for any email (the real backend answers the
///   same whether or not the account exists), except `soon@example.com`
///   (501, as before backend PR #14) and `limit@example.com` (429);
/// * reset password succeeds for any token, except `expired`, `used` and
///   `invalid` (all the same 400: the backend doesn't tell them apart) and
///   `soon` (501).
class MockAuthRemoteDataSource implements AuthRemoteDataSource {
  final Map<String, UserDto> _accounts = {};
  int _tokenCounter = 0;

  @override
  Future<UserDto> signup({
    required String username,
    required String email,
    required String password,
    String? displayName,
  }) async {
    await mockDelay();
    if (email == 'taken@example.com' || _accounts.containsKey(email)) {
      throw mockHttpError(ApiEndpoints.signup, 409, {
        'message': 'Email already registered',
        'details': [
          {'location': 'body', 'path': 'email', 'message': 'This email is already registered'},
        ],
      });
    }
    final user = UserDto(
      id: 'mock-${email.hashCode.abs()}',
      username: username,
      email: email,
      displayName: displayName,
    );
    _accounts[email] = user;
    return user;
  }

  @override
  Future<LoginResponseDto> login({
    required String email,
    required String password,
    String? deviceName,
  }) async {
    await mockDelay();
    if (email == 'wrong@example.com') {
      throw mockHttpError(ApiEndpoints.login, 401, {'message': 'Invalid email or password'});
    }
    final user = _accounts[email] ??
        UserDto(
          id: 'mock-${email.hashCode.abs()}',
          username: email.split('@').first,
          email: email,
          displayName: 'Sara Hassan',
        );
    return LoginResponseDto(user: user, tokens: _newTokens());
  }

  @override
  Future<TokenPair> refresh(String refreshToken) async {
    await mockDelay(300);
    return _newTokens();
  }

  @override
  Future<void> logout(String refreshToken) => mockDelay(200);

  @override
  Future<void> forgotPassword(String email) async {
    await mockDelay();
    if (email == 'soon@example.com') {
      throw mockHttpError(ApiEndpoints.forgotPassword, 501, {'message': 'Not implemented yet'});
    }
    if (email == 'limit@example.com') {
      throw mockHttpError(ApiEndpoints.forgotPassword, 429, {
        'message': 'Too many password reset attempts. Please try again in 15 minutes',
      });
    }
  }

  @override
  Future<void> resetPassword({required String token, required String password}) async {
    await mockDelay();
    if (token == 'expired' || token == 'used' || token == 'invalid') {
      throw mockHttpError(ApiEndpoints.resetPassword, 400, {
        'message': 'This reset link is invalid or has expired',
      });
    }
    if (token == 'soon') {
      throw mockHttpError(ApiEndpoints.resetPassword, 501, {'message': 'Not implemented yet'});
    }
  }

  TokenPair _newTokens() {
    _tokenCounter++;
    return TokenPair(accessToken: 'mock-access-$_tokenCounter', refreshToken: 'mock-refresh-$_tokenCounter');
  }
}
