import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/routing/app_routes.dart';
import '../../../../core/sky/sky_scene.dart';
import '../../../../core/sky/sky_theme.dart';
import '../../../../core/sky/sky_widgets.dart';
import '../../../../core/validation/validators.dart';
import '../cubit/forgot_password_cubit.dart';
import '../widgets/auth_layout.dart';
import '../widgets/auth_note.dart';

/// Forgot password: "Lost your way?" Calls `POST /auth/forgot-password`.
/// When the link goes out, a comet flies into the envelope constellation.
/// The confirmation is the same for every email, so the screen never tells
/// whether an email has an account. A backend without password reset
/// answers 501, and the screen says reset isn't available yet instead of
/// showing an error.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  /// Wait before another link can be requested. The backend allows 5
  /// requests per 15 minutes from one network.
  static const Duration resendCooldown = Duration(seconds: 60);

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _Comet {
  double t = 0;
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _sky = SkyController();
  final List<_Comet> _comets = [];
  double _hit = 0;
  int _shake = 0;
  String _sentTo = '';

  /// Seconds until "Send another comet" works again.
  int _cooldownLeft = 0;
  Timer? _cooldown;

  static const double _envX = 300, _envY = 150;

  @override
  void dispose() {
    _cooldown?.cancel();
    _email.dispose();
    _sky.dispose();
    super.dispose();
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) {
      setState(() => _shake++);
      return;
    }
    _sentTo = _email.text.trim();
    context.read<ForgotPasswordCubit>().submit(_email.text);
  }

  void _back() => context.canPop() ? context.pop() : context.go(AppRoutes.login);

  void _startCooldown() {
    _cooldown?.cancel();
    setState(() => _cooldownLeft = ForgotPasswordScreen.resendCooldown.inSeconds);
    _cooldown = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() => _cooldownLeft--);
      if (_cooldownLeft <= 0) timer.cancel();
    });
  }

  static double _ease(double k) => k < .5 ? 4 * k * k * k : 1 - math.pow(-2 * k + 2, 3).toDouble() / 2;

  void _paint(Canvas canvas, Size size, SkyController sky) {
    final dt = sky.dt;
    final day = sky.day > .5;
    const corners = [[-34.0, -22.0], [34.0, -22.0], [34.0, 22.0], [-34.0, 22.0]];
    final path = Path();
    for (var i = 0; i < corners.length; i++) {
      final p = sky.at(_envX + corners[i][0], _envY + corners[i][1]);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    path.close();
    final flapL = sky.at(_envX - 34, _envY - 22), flapM = sky.at(_envX, _envY + 4), flapR = sky.at(_envX + 34, _envY - 22);
    path
      ..moveTo(flapL.dx, flapL.dy)
      ..lineTo(flapM.dx, flapM.dy)
      ..lineTo(flapR.dx, flapR.dy);
    canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3
          ..color = (day ? Sky.dayStar : Sky.soft).withValues(alpha: (.35 + _hit * .6).clamp(0.0, 1.0)));
    for (final c in [...corners, [0.0, 4.0]]) {
      final p = sky.at(_envX + c[0], _envY + c[1]);
      drawStar(canvas, p.dx, p.dy, 1.6 + _hit * 2, .6 + _hit * .4, day: sky.day);
    }
    _hit *= math.pow(.97, dt).toDouble();
    for (var i = _comets.length - 1; i >= 0; i--) {
      final c = _comets[i];
      c.t += .012 * dt;
      final k = _ease(math.min(1, c.t));
      final u = 1 - k;
      const x0 = Sky.designWidth / 2, y0 = 560.0, cx1 = 40.0, cy1 = 260.0;
      final p = sky.at(u * u * x0 + 2 * u * k * cx1 + k * k * _envX, u * u * y0 + 2 * u * k * cy1 + k * k * _envY);
      for (var j = 0; j < 3; j++) {
        sky.particles.add(SkyParticle(p.dx, p.dy, (sky.rnd() - .5) * 1.2, (sky.rnd() - .5) * 1.2)..life = .8);
      }
      drawStar(canvas, p.dx, p.dy, 4.5, 1, day: sky.day);
      if (c.t >= 1) {
        _comets.removeAt(i);
        _sky.burst(sky.at(_envX, _envY), 50, speed: 5);
        _hit = 1;
        HapticFeedback.lightImpact();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return BlocConsumer<ForgotPasswordCubit, ForgotPasswordState>(
      listenWhen: (a, b) => a.status != b.status,
      listener: (context, state) {
        if (state.status == ForgotPasswordStatus.sent) {
          HapticFeedback.selectionClick();
          _comets.add(_Comet());
          _startCooldown();
        }
        if (state.status == ForgotPasswordStatus.failure) {
          HapticFeedback.mediumImpact();
          setState(() => _shake++);
        }
      },
      builder: (context, state) {
        // Stays true while sending again, or when sending again fails.
        final sent = state.hasSent;
        final unavailable = state.status == ForgotPasswordStatus.unavailable;
        final coolingDown = sent && _cooldownLeft > 0;
        return AuthLayout(
          controller: _sky,
          layers: [_paint],
          top: 300,
          onBack: _back,
          maxWidth: authFormMaxWidth,
          children: [
            const SkyHeading(before: 'Lost your\n', accent: 'way?', size: 44),
            const SizedBox(height: 10),
            Text(
              'We will send a comet to your inbox with a link to set a new password. '
              'The link works once, for 30 minutes.',
              style: Sky.body2(size: 14, color: tokens.muted, height: 1.45),
            ),
            const SizedBox(height: 28),
            Shake(
              trigger: _shake,
              child: AutofillGroup(
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SkyField(
                        label: 'Email',
                        controller: _email,
                        hint: 'you@example.com',
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.email],
                        validator: Validators.compose([
                          Validators.required('Enter your email'),
                          Validators.email(),
                        ]),
                        serverError: state.fieldError('email'),
                        onChanged: (_) => context.read<ForgotPasswordCubit>().clearError(),
                        onSubmitted: (_) => _submit(),
                      ),
                      const SizedBox(height: 18),
                      if (state.bannerMessage != null) ...[
                        SkyErrorNote(state.bannerMessage!),
                        const SizedBox(height: 12),
                      ],
                      SkyButton(
                        label: !sent
                            ? 'Send reset link'
                            : coolingDown
                                ? 'Send another comet in $_cooldownLeft s'
                                : 'Send another comet',
                        loading: state.isSubmitting,
                        onPressed: unavailable || coolingDown ? null : _submit,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (sent || unavailable) ...[
              const SizedBox(height: 20),
              Rise(
                // Once sent, wait for the comet to reach the envelope.
                delay: Duration(milliseconds: sent ? 1000 : 0),
                child: sent
                    ? AuthNote(
                        title: 'Comet delivered ✦',
                        message: TextSpan(children: [
                          const TextSpan(text: 'If an account uses '),
                          TextSpan(text: _sentTo, style: TextStyle(fontWeight: FontWeight.w700, color: tokens.fg)),
                          const TextSpan(text: ', a reset link is waiting there. It works once, for 30 minutes.'),
                        ]),
                        actions: [
                          SkyLink(
                            label: 'I have a reset link',
                            size: 13,
                            weight: FontWeight.w700,
                            onTap: () => context.push(AppRoutes.resetPassword),
                          ),
                          SkyLink(label: 'Back to log in', size: 13, onTap: _back),
                        ],
                      )
                    : AuthNote(
                        symbol: '✧',
                        title: 'Not available yet',
                        message: const TextSpan(
                          text: 'Password reset is coming in the next version. '
                              'If you remember your password, go back and log in.',
                        ),
                        actions: [SkyLink(label: 'Back to log in', size: 13, weight: FontWeight.w700, onTap: _back)],
                      ),
              ),
            ] else ...[
              const SizedBox(height: 14),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 4,
                children: [
                  Text('Remembered it?', style: Sky.body2(size: 14, color: tokens.muted)),
                  SkyLink(label: 'Back to log in', onTap: _back),
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}
