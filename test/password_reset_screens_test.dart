import 'package:dawenha/core/networking/api_error.dart';
import 'package:dawenha/core/networking/api_result.dart';
import 'package:dawenha/core/routing/app_routes.dart';
import 'package:dawenha/features/auth/presentation/cubit/forgot_password_cubit.dart';
import 'package:dawenha/features/auth/presentation/cubit/login_cubit.dart';
import 'package:dawenha/features/auth/presentation/cubit/reset_password_cubit.dart';
import 'package:dawenha/features/auth/presentation/screens/forgot_password_screen.dart';
import 'package:dawenha/features/auth/presentation/screens/login_screen.dart';
import 'package:dawenha/features/auth/presentation/screens/reset_password_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import 'fake_auth_repository.dart';

/// The three auth routes this task touches, with cubits on [repository].
Widget _app(FakeAuthRepository repository, {required String initialLocation}) {
  final router = GoRouter(
    initialLocation: initialLocation,
    routes: [
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => BlocProvider(
          create: (_) => LoginCubit(repository),
          child: const LoginScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.forgotPassword,
        builder: (context, state) => BlocProvider(
          create: (_) => ForgotPasswordCubit(repository),
          child: const ForgotPasswordScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.resetPassword,
        builder: (context, state) => BlocProvider(
          create: (_) => ResetPasswordCubit(repository),
          child: ResetPasswordScreen(token: state.uri.queryParameters['token']),
        ),
      ),
    ],
  );
  return MaterialApp.router(routerConfig: router);
}

void main() {
  // Tests have no internet: use the platform font instead of downloading.
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  late FakeAuthRepository repository;

  setUp(() => repository = FakeAuthRepository());

  Future<void> pumpApp(WidgetTester tester, String location) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(repository, initialLocation: location));
    await tester.pumpAndSettle();
  }

  testWidgets('"Forgot password?" on log in opens Forgot password', (tester) async {
    await pumpApp(tester, AppRoutes.login);
    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();
    expect(find.text('Send reset link'), findsOneWidget);
  });

  testWidgets('Forgot password checks the email', (tester) async {
    await pumpApp(tester, AppRoutes.forgotPassword);

    await tester.tap(find.text('Send reset link'));
    await tester.pump();
    expect(find.text('Enter your email'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), 'not-an-email');
    await tester.pump();
    expect(find.text('Enter a valid email address'), findsOneWidget);
    expect(repository.forgotEmails, isEmpty);
  });

  for (final email in ['registered@example.com', 'nobody@example.com']) {
    testWidgets('"Check your inbox" looks the same for $email', (tester) async {
      await pumpApp(tester, AppRoutes.forgotPassword);
      await tester.enterText(find.byType(TextFormField), email);
      await tester.tap(find.text('Send reset link'));
      await tester.pump();
      await tester.pump();

      expect(find.text('Check your inbox'), findsOneWidget);
      expect(
        find.textContaining('If an account exists for that email, we sent it a reset link.'),
        findsOneWidget,
      );
      expect(find.text('Back to log in'), findsOneWidget);
      expect(find.text('Send again in 60 s'), findsOneWidget);
      expect(find.textContaining(email), findsNothing);
    });
  }

  testWidgets('"Send again" works after the cooldown', (tester) async {
    await pumpApp(tester, AppRoutes.forgotPassword);
    await tester.enterText(find.byType(TextFormField), 'sara@example.com');
    await tester.tap(find.text('Send reset link'));
    await tester.pump();
    await tester.pump(ForgotPasswordScreen.resendCooldown);

    await tester.tap(find.text('Send again'));
    await tester.pump();
    await tester.pump();
    expect(repository.forgotEmails, ['sara@example.com', 'sara@example.com']);
    expect(find.text('Send again in 60 s'), findsOneWidget);
  });

  testWidgets('Reset password shows a mismatch under Confirm password', (tester) async {
    await pumpApp(tester, '${AppRoutes.resetPassword}?token=abc');
    final fields = find.byType(TextFormField);
    expect(fields, findsNWidgets(2), reason: 'no paste field when the link has a token');

    await tester.enterText(fields.at(0), 'new password 1');
    await tester.enterText(fields.at(1), 'new password 2');
    await tester.pump();
    expect(find.text("Passwords don't match"), findsOneWidget);

    await tester.tap(find.text('Save new password'));
    await tester.pump();
    expect(repository.resetCalls, isEmpty);
  });

  testWidgets('Reset password without a token asks for the link', (tester) async {
    await pumpApp(tester, AppRoutes.resetPassword);
    expect(find.text('Reset link or code'), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(3));

    await tester.enterText(find.byType(TextFormField).at(0), 'http://localhost:3000/#/reset-password?token=xyz');
    await tester.enterText(find.byType(TextFormField).at(1), 'new password 1');
    await tester.enterText(find.byType(TextFormField).at(2), 'new password 1');
    await tester.tap(find.text('Save new password'));
    await tester.pumpAndSettle();
    expect(repository.resetCalls.single.token, 'xyz');
  });

  testWidgets('An expired link explains why and offers a new one', (tester) async {
    repository.resetResult = ApiFailure(
      ApiError.fromResponse(400, {'message': 'This reset link is invalid or has expired'})
          .copyWith(fieldErrors: {'token': 'invalid'}),
    );
    await pumpApp(tester, '${AppRoutes.resetPassword}?token=expired');

    await tester.enterText(find.byType(TextFormField).at(0), 'new password 1');
    await tester.enterText(find.byType(TextFormField).at(1), 'new password 1');
    await tester.tap(find.text('Save new password'));
    await tester.pumpAndSettle();

    expect(find.text("This link doesn't work"), findsOneWidget);
    expect(find.textContaining('30 minutes'), findsOneWidget);

    await tester.tap(find.text('Request a new link'));
    await tester.pumpAndSettle();
    expect(find.text('Send reset link'), findsOneWidget);
  });

  testWidgets('Success goes to log in with a message', (tester) async {
    await pumpApp(tester, '${AppRoutes.resetPassword}?token=abc');
    await tester.enterText(find.byType(TextFormField).at(0), 'new password 1');
    await tester.enterText(find.byType(TextFormField).at(1), 'new password 1');
    await tester.tap(find.text('Save new password'));
    await tester.pumpAndSettle();

    expect(find.text('Password changed. Log in with your new password.'), findsOneWidget);
    expect(find.text('Forgot password?'), findsOneWidget);
  });
}
