import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/helpers/form_status.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/sky/ghost_finger.dart';
import '../../../../core/sky/sky_scene.dart';
import '../../../../core/sky/sky_theme.dart';
import '../../../../core/sky/sky_widgets.dart';
import '../../../../core/validation/validators.dart';
import '../cubit/login_cubit.dart';
import '../widgets/auth_layout.dart';
import '../widgets/rate_limit_note.dart';

/// Log in. Each letter of the password lights one of twelve stars. A wrong
/// password makes them fall and shakes the form; the right one warps the sky
/// on the way in.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _sky = SkyController();
  final _stars = PasswordConstellation();
  bool _obscured = true;
  int _shake = 0;

  @override
  void initState() {
    super.initState();
    _sky.hints([
      GhostHint(GhostKind.tap, [() => _sky.at(195, 560)], label: 'type a password'),
    ], max: 2);
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _sky.dispose();
    super.dispose();
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) {
      setState(() => _shake++);
      return;
    }
    context.read<LoginCubit>().submit(email: _email.text, password: _password.text);
  }

  void _changed() {
    context.read<LoginCubit>().clearError();
    _stars.setCount(_password.text.length, _sky);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return BlocConsumer<LoginCubit, LoginState>(
      listenWhen: (a, b) => a.status != b.status,
      listener: (context, state) {
        if (state.status == FormStatus.failure) {
          _stars.fail(_sky);
          HapticFeedback.mediumImpact();
          setState(() => _shake++);
        } else if (state.status == FormStatus.success) {
          _stars.win(_sky);
        }
      },
      builder: (context, state) {
        final error = state.bannerMessage;
        return AuthLayout(
          controller: _sky,
          layers: [_stars.paint],
          top: 330,
          children: [
            const SkyHeading(before: 'Welcome\n', accent: 'back.', size: 44),
            const SizedBox(height: 10),
            Text('Every letter you type lights a star.', style: Sky.body2(size: 14, color: tokens.muted)),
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
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.email],
                        validator: Validators.compose([
                          Validators.required('Enter your email'),
                          Validators.email(),
                        ]),
                        serverError: state.fieldError('email'),
                        onChanged: (_) => context.read<LoginCubit>().clearError(),
                      ),
                      const SizedBox(height: 14),
                      SkyField(
                        label: 'Password',
                        controller: _password,
                        hint: 'Type to light your stars',
                        obscureText: _obscured,
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.password],
                        validator: Validators.required('Enter your password'),
                        serverError: state.fieldError('password'),
                        onChanged: (_) => _changed(),
                        onSubmitted: (_) => _submit(),
                        suffix: SkyEyeButton(obscured: _obscured, onPressed: () => setState(() => _obscured = !_obscured)),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: error == null
                                ? const SizedBox.shrink()
                                : Semantics(
                                    liveRegion: true,
                                    child: Text(error,
                                        style: Sky.body2(size: 13, color: tokens.day ? const Color(0xFFC0392B) : Sky.error)),
                                  ),
                          ),
                          const SizedBox(width: 12),
                          SkyLink(label: 'Forgot password?', size: 13, onTap: () => context.push(AppRoutes.forgotPassword)),
                        ],
                      ),
                      if (state.blockedUntil != null) ...[
                        const SizedBox(height: 12),
                        RateLimitNote(
                          message: state.error?.message ?? AppStrings.tooManyAttempts,
                          until: state.blockedUntil!,
                          onDone: context.read<LoginCubit>().unblock,
                        ),
                      ],
                      const SizedBox(height: 20),
                      SkyButton(label: 'Log in', loading: state.isSubmitting, onPressed: state.blockedUntil != null ? null : _submit),
                      const SizedBox(height: 16),
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 4,
                        children: [
                          Text('New here?', style: Sky.body2(size: 14, color: tokens.muted)),
                          SkyLink(label: 'Create your sky', onTap: () => context.push(AppRoutes.register)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Lamp {
  _Lamp(this.x, this.y0) : y = y0;

  final double x;
  final double y0;
  double y;
  double lit = 0;
  double target = 0;
  double vy = 0;
  bool falling = false;
}

/// Twelve stars at the top of the log in screen that light up with the
/// password's length. Shared by Log in and the app lock screen.
class PasswordConstellation {
  PasswordConstellation({this.caption = '— your private constellation —'});

  final String caption;
  final List<_Lamp> _lamps = [
    for (final p in const [
      [60.0, 150.0], [112.0, 102.0], [168.0, 140.0], [214.0, 86.0], [270.0, 118.0], [318.0, 70.0], //
      [300.0, 190.0], [236.0, 230.0], [160.0, 220.0], [96.0, 250.0], [208.0, 168.0], [340.0, 260.0],
    ])
      _Lamp(p[0], p[1]),
  ];
  int _n = 0;

  void setCount(int k, SkyController sky) {
    final previous = _n;
    _n = math.min(_lamps.length, k);
    for (var i = 0; i < _lamps.length; i++) {
      final c = _lamps[i];
      c.target = i < _n ? 1 : 0;
      if (i < _n) {
        c.falling = false;
        c.vy = 0;
        c.y = c.y0;
      }
    }
    if (_n > previous && _n > 0) {
      final c = _lamps[_n - 1];
      sky.burst(sky.at(c.x, c.y), 10, speed: 2.4);
    }
  }

  void fail(SkyController sky) {
    for (final c in _lamps) {
      if (c.target > 0) {
        c.falling = true;
        c.vy = -2 - sky.rnd() * 2;
      }
    }
  }

  void win(SkyController sky) {
    for (final c in _lamps) {
      sky.burst(sky.at(c.x, c.y), 12, speed: 4);
    }
    sky.playWarp();
  }

  void paint(Canvas canvas, Size size, SkyController sky) {
    final dt = sky.dt;
    for (final c in _lamps) {
      c.lit += (c.target - c.lit) * math.min(1, .18 * dt);
      if (c.falling) {
        c.vy += .5 * dt;
        c.y += c.vy * dt;
        if (sky.ay(c.y) > size.height + 40) {
          c.falling = false;
          c.target = 0;
          c.lit = 0;
          c.y = c.y0;
        }
      }
    }
    final line = Paint()
      ..strokeWidth = 1.4
      ..color = sky.day > .5 ? Sky.dayStar : Sky.soft;
    for (var i = 1; i < _lamps.length; i++) {
      final a = _lamps[i - 1], b = _lamps[i];
      final k = math.min(a.lit, b.lit);
      if (k < .05) continue;
      final pa = sky.at(a.x, a.y);
      final pb = sky.at(a.x + (b.x - a.x) * k, a.y + (b.y - a.y) * k);
      canvas.drawLine(pa, pb, line..color = line.color.withValues(alpha: k * .7));
    }
    for (var i = 0; i < _lamps.length; i++) {
      final c = _lamps[i];
      final p = sky.at(c.x, c.y);
      drawStar(canvas, p.dx, p.dy, 1.2 + c.lit * 2.6 + (c.lit > .5 ? math.sin(sky.t * 3 + i) * .4 : 0), .25 + c.lit * .75,
          day: sky.day);
    }
    if (_n == 0 && caption.isNotEmpty) {
      drawSkyText(canvas, caption, sky.at(Sky.designWidth / 2, 300),
          Sky.body2(size: 12, weight: FontWeight.w500, color: sky.day > .5 ? Sky.dayMuted : Sky.muted),
          align: TextAlign.center, alpha: .6);
    }
  }
}
