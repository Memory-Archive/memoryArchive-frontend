import 'package:dawenha/core/networking/api_error.dart';
import 'package:dawenha/core/networking/api_result.dart';
import 'package:dawenha/core/networking/mock_http_error.dart';
import 'package:dawenha/features/auth/presentation/cubit/forgot_password_cubit.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_auth_repository.dart';

void main() {
  late FakeAuthRepository repository;
  late ForgotPasswordCubit cubit;

  setUp(() {
    repository = FakeAuthRepository();
    cubit = ForgotPasswordCubit(repository);
  });

  tearDown(() => cubit.close());

  Future<List<ForgotPasswordState>> run(Future<void> Function() action) async {
    final states = <ForgotPasswordState>[];
    final subscription = cubit.stream.listen(states.add);
    await action();
    await Future<void>.delayed(Duration.zero);
    await subscription.cancel();
    return states;
  }

  test('starts idle', () {
    expect(cubit.state.status, ForgotPasswordStatus.idle);
    expect(cubit.state.hasSent, isFalse);
  });

  test('submitting -> sent on success', () async {
    final states = await run(() => cubit.submit('sara@example.com'));
    expect(states.map((s) => s.status), [ForgotPasswordStatus.submitting, ForgotPasswordStatus.sent]);
    expect(cubit.state.hasSent, isTrue);
    expect(repository.forgotEmails, ['sara@example.com']);
  });

  test('a validation error goes under the email field', () async {
    repository.forgotResult = ApiFailure(ApiError.fromResponse(400, {
      'message': 'Validation failed',
      'details': [
        {'location': 'body', 'path': 'email', 'message': 'Invalid email address'},
      ],
    }));
    final states = await run(() => cubit.submit('bad'));
    expect(states.last.status, ForgotPasswordStatus.failure);
    expect(states.last.fieldError('email'), 'Invalid email address');
    expect(states.last.bannerMessage, isNull);
  });

  test('501 shows "not available yet"', () async {
    repository.forgotResult = ApiFailure(ApiError.fromResponse(501, {'message': 'Not implemented yet'}));
    final states = await run(() => cubit.submit('sara@example.com'));
    expect(states.last.status, ForgotPasswordStatus.unavailable);
  });

  test('a network problem shows a banner', () async {
    repository.forgotResult = ApiFailure(ApiError.fromDio(DioException(
      requestOptions: RequestOptions(path: '/auth/forgot-password'),
      type: DioExceptionType.connectionError,
    )));
    final states = await run(() => cubit.submit('sara@example.com'));
    expect(states.last.status, ForgotPasswordStatus.failure);
    expect(states.last.bannerMessage, isNotNull);
    expect(states.last.error!.isConnectionProblem, isTrue);
  });

  test('rate limit keeps "Check your inbox" and shows the server message', () async {
    await cubit.submit('sara@example.com');
    repository.forgotResult = ApiFailure(ApiError.fromDio(mockHttpError('/auth/forgot-password', 429, {
      'message': 'Too many password reset attempts. Please try again in 15 minutes',
    })));
    final states = await run(cubit.resend);
    expect(states.first.status, ForgotPasswordStatus.submitting);
    expect(states.first.hasSent, isTrue);
    expect(states.last.status, ForgotPasswordStatus.failure);
    expect(states.last.hasSent, isTrue);
    expect(states.last.error!.type, ApiErrorType.tooManyRequests);
    expect(states.last.error!.message, contains('15 minutes'));
  });

  test('resend uses the same email and counts the send', () async {
    await cubit.submit('sara@example.com');
    await cubit.resend();
    expect(repository.forgotEmails, ['sara@example.com', 'sara@example.com']);
    expect(cubit.state.sentCount, 2);
  });

  test('a second submit while submitting is ignored', () async {
    final first = cubit.submit('sara@example.com');
    await cubit.submit('sara@example.com');
    await first;
    expect(repository.forgotEmails, hasLength(1));
  });

  test('reset goes back to an empty form', () async {
    await cubit.submit('sara@example.com');
    cubit.reset();
    expect(cubit.state.hasSent, isFalse);
    await cubit.resend();
    expect(repository.forgotEmails, hasLength(1));
  });
}
