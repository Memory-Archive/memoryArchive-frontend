import 'package:dawenha/core/networking/api_error.dart';
import 'package:dawenha/core/networking/api_result.dart';
import 'package:dawenha/core/networking/mock_http_error.dart';
import 'package:dawenha/core/networking/token_pair.dart';
import 'package:dawenha/core/session/app_user.dart';
import 'package:dawenha/core/session/session_manager.dart';
import 'package:dawenha/core/storage/token_storage.dart';
import 'package:dawenha/features/auth/data/data_sources/auth_remote_data_source.dart';
import 'package:dawenha/features/auth/data/models/login_response_dto.dart';
import 'package:dawenha/features/auth/data/models/user_dto.dart';
import 'package:dawenha/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Throws [error] when set, like the real data source does for HTTP errors.
class _FakeRemote implements AuthRemoteDataSource {
  Object? error;
  String? sentEmail;
  ({String token, String password})? sentReset;

  @override
  Future<void> forgotPassword(String email) async {
    sentEmail = email;
    if (error != null) throw error!;
  }

  @override
  Future<void> resetPassword({required String token, required String password}) async {
    sentReset = (token: token, password: password);
    if (error != null) throw error!;
  }

  @override
  Future<LoginResponseDto> login({required String email, required String password, String? deviceName}) =>
      throw UnimplementedError();

  @override
  Future<void> logout(String refreshToken) => throw UnimplementedError();

  @override
  Future<TokenPair> refresh(String refreshToken) => throw UnimplementedError();

  @override
  Future<UserDto> signup({
    required String username,
    required String email,
    required String password,
    String? displayName,
  }) =>
      throw UnimplementedError();
}

class _FakeTokenStorage extends TokenStorage {
  _FakeTokenStorage() : super(const FlutterSecureStorage());

  bool cleared = false;

  @override
  Future<void> clear() async => cleared = true;
}

void main() {
  late _FakeRemote remote;
  late _FakeTokenStorage tokens;
  late SessionManager session;
  late AuthRepositoryImpl repository;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    remote = _FakeRemote();
    tokens = _FakeTokenStorage();
    session = SessionManager(await SharedPreferences.getInstance());
    repository = AuthRepositoryImpl(remote: remote, tokenStorage: tokens, session: session);
  });

  ApiError errorOf(ApiResult<bool> result) => switch (result) {
        ApiFailure(:final error) => error,
        ApiSuccess() => fail('expected a failure'),
      };

  DioException reset400(Map<String, dynamic> body) => mockHttpError('/auth/reset-password', 400, body);

  group('forgotPassword', () {
    test('trims and lowercases the email, then succeeds', () async {
      final result = await repository.forgotPassword('  Sara@Example.COM ');
      expect(result, isA<ApiSuccess<bool>>());
      expect(remote.sentEmail, 'sara@example.com');
    });

    test('429 keeps the backend message', () async {
      remote.error = mockHttpError('/auth/forgot-password', 429, {
        'message': 'Too many password reset attempts. Please try again in 15 minutes',
      });
      final error = errorOf(await repository.forgotPassword('sara@example.com'));
      expect(error.type, ApiErrorType.tooManyRequests);
      expect(error.message, 'Too many password reset attempts. Please try again in 15 minutes');
    });

    test('501 is "not implemented"', () async {
      remote.error = mockHttpError('/auth/forgot-password', 501, {'message': 'Not implemented yet'});
      expect(errorOf(await repository.forgotPassword('sara@example.com')).isNotImplemented, isTrue);
    });
  });

  group('resetPassword', () {
    test('sends the token and password and succeeds', () async {
      final result = await repository.resetPassword(token: ' abc ', password: 'new password 1');
      expect(result, isA<ApiSuccess<bool>>());
      expect(remote.sentReset?.token, 'abc');
      expect(remote.sentReset?.password, 'new password 1');
      expect(tokens.cleared, isFalse, reason: 'nobody was logged in');
    });

    test('success ends a logged-in session on this device', () async {
      session.setAuthenticated(const AppUser(id: '1', username: 'sara', email: 'sara@example.com'));
      await repository.resetPassword(token: 'abc', password: 'new password 1');
      expect(tokens.cleared, isTrue);
      expect(session.status, SessionStatus.unauthenticated);
    });

    test('"invalid or has expired" (expired, used or unknown) becomes a token error', () async {
      remote.error = reset400({'message': 'This reset link is invalid or has expired'});
      final error = errorOf(await repository.resetPassword(token: 'expired', password: 'new password 1'));
      expect(error.messageFor('token'), isNotNull);
      expect(error.message, AuthRepositoryImpl.invalidResetLinkMessage);
    });

    test('a missing token (validation detail on token) becomes a token error', () async {
      remote.error = reset400({
        'message': 'Validation failed',
        'details': [
          {'location': 'body', 'path': 'token', 'message': 'Invalid input: expected string, received undefined'},
        ],
      });
      final error = errorOf(await repository.resetPassword(token: '', password: 'new password 1'));
      expect(error.messageFor('token'), AuthRepositoryImpl.invalidResetLinkMessage);
    });

    test('a password rule error stays on the password field', () async {
      remote.error = reset400({
        'message': 'Validation failed',
        'details': [
          {'location': 'body', 'path': 'password', 'message': 'Too small: expected string to have >=8 characters'},
        ],
      });
      final error = errorOf(await repository.resetPassword(token: 'abc', password: 'short'));
      expect(error.messageFor('token'), isNull);
      expect(error.messageFor('password'), contains('8'));
    });

    test('429 keeps the backend message', () async {
      remote.error = mockHttpError('/auth/reset-password', 429, {
        'message': 'Too many password reset attempts. Please try again in 15 minutes',
      });
      final error = errorOf(await repository.resetPassword(token: 'abc', password: 'new password 1'));
      expect(error.type, ApiErrorType.tooManyRequests);
      expect(error.messageFor('token'), isNull);
    });

    test('501 is "not implemented"', () async {
      remote.error = mockHttpError('/auth/reset-password', 501, {'message': 'Not implemented yet'});
      final error = errorOf(await repository.resetPassword(token: 'abc', password: 'new password 1'));
      expect(error.isNotImplemented, isTrue);
    });

    test('server unreachable is a connection problem', () async {
      remote.error = DioException(
        requestOptions: RequestOptions(path: '/auth/reset-password'),
        type: DioExceptionType.connectionError,
      );
      final error = errorOf(await repository.resetPassword(token: 'abc', password: 'new password 1'));
      expect(error.isConnectionProblem, isTrue);
    });
  });
}
