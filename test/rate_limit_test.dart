import 'package:dawenha/core/networking/api_error.dart';
import 'package:dawenha/core/networking/api_result.dart';
import 'package:dawenha/core/session/app_user.dart';
import 'package:dawenha/features/auth/presentation/cubit/login_cubit.dart';
import 'package:dawenha/features/auth/presentation/cubit/register_cubit.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_auth_repository.dart';

class _RateLimitedAuth extends FakeAuthRepository {
  ApiResult<AppUser>? result;

  @override
  Future<ApiResult<AppUser>> login({required String email, required String password}) async => result!;

  @override
  Future<ApiResult<AppUser>> register({required String username, required String email, required String password}) async =>
      result!;
}

ApiError _tooMany({Map<String, List<String>> headers = const {}}) {
  final request = RequestOptions(path: '/auth/login');
  return ApiError.fromDio(DioException(
    requestOptions: request,
    type: DioExceptionType.badResponse,
    response: Response<dynamic>(
      requestOptions: request,
      statusCode: 429,
      data: {'message': 'Too many login attempts. Please try again in 15 minutes'},
      headers: Headers.fromMap(headers),
    ),
  ));
}

void main() {
  group('ApiError 429', () {
    test('reads Retry-After in seconds and keeps the server message', () {
      final error = _tooMany(headers: {'retry-after': ['90']});
      expect(error.isRateLimited, isTrue);
      expect(error.retryAfter, const Duration(seconds: 90));
      expect(error.message, 'Too many login attempts. Please try again in 15 minutes');
    });

    test('reads RateLimit-Reset from express-rate-limit', () {
      expect(_tooMany(headers: {'ratelimit-reset': ['42']}).retryAfter, const Duration(seconds: 42));
    });

    test('reads the combined RateLimit header', () {
      expect(_tooMany(headers: {'ratelimit': ['limit=5, remaining=0, reset=30']}).retryAfter, const Duration(seconds: 30));
    });

    test('no header: no wait time', () {
      expect(_tooMany().retryAfter, isNull);
    });

    test('other errors never carry a wait time', () {
      expect(ApiError.fromResponse(400, {}, retryAfter: const Duration(seconds: 5)).retryAfter, isNull);
    });
  });

  group('Log in after 429', () {
    late _RateLimitedAuth auth;
    late LoginCubit cubit;

    setUp(() {
      auth = _RateLimitedAuth()..result = ApiFailure(_tooMany(headers: {'retry-after': ['60']}));
      cubit = LoginCubit(auth);
    });

    tearDown(() => cubit.close());

    test('blocks for the time the server asked, with its own note', () async {
      await cubit.submit(email: 'sara@example.com', password: 'secret123');
      expect(cubit.state.isBlocked, isTrue);
      final wait = cubit.state.blockedUntil!.difference(DateTime.now());
      expect(wait.inSeconds, inInclusiveRange(55, 60));
      expect(cubit.state.bannerMessage, isNull, reason: 'the countdown note shows the message instead');
    });

    test('typing does not hide it, and submitting again does nothing', () async {
      await cubit.submit(email: 'sara@example.com', password: 'secret123');
      cubit.clearError();
      expect(cubit.state.isBlocked, isTrue);
      auth.result = const ApiSuccess(AppUser(id: 'u1', username: 'sara', email: 'sara@example.com'));
      await cubit.submit(email: 'sara@example.com', password: 'secret123');
      expect(cubit.state.isBlocked, isTrue);
    });

    test('unblock lets the user try again', () async {
      await cubit.submit(email: 'sara@example.com', password: 'secret123');
      cubit.unblock();
      expect(cubit.state.blockedUntil, isNull);
      expect(cubit.state.error, isNull);
    });

    test('no Retry-After: waits a minute', () async {
      auth.result = ApiFailure(_tooMany());
      await cubit.submit(email: 'sara@example.com', password: 'secret123');
      final wait = cubit.state.blockedUntil!.difference(DateTime.now());
      expect(wait.inSeconds, inInclusiveRange(55, 60));
    });
  });

  test('Create account is blocked the same way', () async {
    final auth = _RateLimitedAuth()..result = ApiFailure(_tooMany(headers: {'retry-after': ['30']}));
    final cubit = RegisterCubit(auth);
    await cubit.submit(username: 'sara', email: 'sara@example.com', password: 'secret123');
    expect(cubit.state.isBlocked, isTrue);
    await cubit.close();
  });
}
