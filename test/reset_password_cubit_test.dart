import 'package:dawenha/core/networking/api_error.dart';
import 'package:dawenha/core/networking/api_result.dart';
import 'package:dawenha/features/auth/presentation/cubit/reset_password_cubit.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_auth_repository.dart';

void main() {
  late FakeAuthRepository repository;
  late ResetPasswordCubit cubit;

  setUp(() {
    repository = FakeAuthRepository();
    cubit = ResetPasswordCubit(repository);
  });

  tearDown(() => cubit.close());

  Future<List<ResetPasswordState>> run(Future<void> Function() action) async {
    final states = <ResetPasswordState>[];
    final subscription = cubit.stream.listen(states.add);
    await action();
    await Future<void>.delayed(Duration.zero);
    await subscription.cancel();
    return states;
  }

  Future<List<ResetPasswordState>> submit([String token = 'abc123']) =>
      run(() => cubit.submit(token: token, password: 'new password 1'));

  // What the repository returns when the link can't be used.
  ApiFailure<bool> invalidLink() => ApiFailure(
        ApiError.fromResponse(400, {'message': 'This reset link is invalid or has expired'})
            .copyWith(fieldErrors: {'token': 'This reset link is invalid, has expired or was already used.'}),
      );

  test('starts idle', () => expect(cubit.state.status, ResetPasswordStatus.idle));

  test('submitting -> success', () async {
    final states = await submit();
    expect(states.map((s) => s.status), [ResetPasswordStatus.submitting, ResetPasswordStatus.success]);
    expect(repository.resetCalls.single.token, 'abc123');
    expect(repository.resetCalls.single.password, 'new password 1');
  });

  test('expired link -> invalidLink', () async {
    repository.resetResult = invalidLink();
    final states = await submit('expired');
    expect(states.last.status, ResetPasswordStatus.invalidLink);
  });

  test('already used link -> invalidLink (same backend answer)', () async {
    repository.resetResult = invalidLink();
    final states = await submit('used');
    expect(states.last.status, ResetPasswordStatus.invalidLink);
  });

  test('unknown token -> invalidLink', () async {
    repository.resetResult = invalidLink();
    final states = await submit('nope');
    expect(states.last.status, ResetPasswordStatus.invalidLink);
  });

  test('missing token -> invalidLink without calling the backend', () async {
    final states = await submit('  ');
    expect(states.single.status, ResetPasswordStatus.invalidLink);
    expect(repository.resetCalls, isEmpty);
  });

  test('a password rule error goes under the password field', () async {
    repository.resetResult = ApiFailure(ApiError.fromResponse(400, {
      'message': 'Validation failed',
      'details': [
        {'location': 'body', 'path': 'password', 'message': 'Too small: expected string to have >=8 characters'},
      ],
    }));
    final states = await submit();
    expect(states.last.status, ResetPasswordStatus.failure);
    expect(states.last.fieldError('password'), contains('8'));
    expect(states.last.bannerMessage, isNull);
  });

  test('network problem -> failure with a banner', () async {
    repository.resetResult = ApiFailure(ApiError.fromDio(DioException(
      requestOptions: RequestOptions(path: '/auth/reset-password'),
      type: DioExceptionType.connectionError,
    )));
    final states = await submit();
    expect(states.last.status, ResetPasswordStatus.failure);
    expect(states.last.bannerMessage, isNotNull);
  });

  test('rate limited -> failure with the server message', () async {
    repository.resetResult = ApiFailure(ApiError.fromResponse(429, {
      'message': 'Too many password reset attempts. Please try again in 15 minutes',
    }));
    final states = await submit();
    expect(states.last.status, ResetPasswordStatus.failure);
    expect(states.last.bannerMessage, contains('15 minutes'));
  });

  test('501 -> unavailable', () async {
    repository.resetResult = ApiFailure(ApiError.fromResponse(501, {'message': 'Not implemented yet'}));
    final states = await submit();
    expect(states.last.status, ResetPasswordStatus.unavailable);
  });

  test('clearError hides a failure', () async {
    repository.resetResult = ApiFailure(ApiError.fromResponse(500, {'message': 'boom'}));
    await submit();
    cubit.clearError();
    expect(cubit.state.status, ResetPasswordStatus.idle);
  });
}
