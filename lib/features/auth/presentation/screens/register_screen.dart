import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/helpers/form_status.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/sky/sky_scene.dart';
import '../../../../core/sky/sky_theme.dart';
import '../../../../core/sky/sky_widgets.dart';
import '../../../../core/validation/validators.dart';
import '../cubit/register_cubit.dart';
import '../widgets/auth_layout.dart';
import '../widgets/password_strength_meter.dart';
import '../widgets/rate_limit_note.dart';

/// Sign up: "Name your star." The username grows a star at the top, and each
/// step of password strength links one more star to it. Creating the account
/// sets off a nova.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _sky = SkyController();
  bool _obscured = true;
  int _shake = 0;

  // The star being named, in the design frame.
  static const double _cx = Sky.designWidth / 2, _cy = 170;
  final List<List<double>> _sat = [
    for (final p in const [[-120.0, -40.0], [-70.0, 70.0], [80.0, 80.0], [125.0, -30.0], [10.0, -110.0]]) [_cx + p[0], _cy + p[1], 0],
  ];
  String _name = '';
  int _strength = 0;
  double _glow = 0;
  double _nova = 0;
  double _ring = 0;

  @override
  void dispose() {
    _username.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    _sky.dispose();
    super.dispose();
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) {
      setState(() => _shake++);
      return;
    }
    context.read<RegisterCubit>().submit(
          username: _username.text,
          email: _email.text,
          password: _password.text,
        );
  }

  void _onEdited(String _) => context.read<RegisterCubit>().clearError();

  void _nameChanged(String v) {
    _onEdited(v);
    if (v.length > _name.length) _sky.burst(_sky.at(_cx, _cy), 8, speed: 2);
    _name = v.trim();
  }

  void _passwordChanged(String v) {
    _onEdited(v);
    final k = v.isEmpty ? 0 : passwordStrength(v);
    if (k > _strength && k < _sat.length) _sky.burst(_sky.at(_sat[k][0], _sat[k][1]), 14, speed: 3);
    _strength = k;
  }

  void _novaBurst() {
    _nova = 1;
    _ring = 0;
    HapticFeedback.heavyImpact();
    for (var i = 0; i < 4; i++) {
      Future<void>.delayed(Duration(milliseconds: i * 90), () {
        if (mounted) _sky.burst(_sky.at(_cx, _cy), 70, speed: 7);
      });
    }
  }

  void _paint(Canvas canvas, Size size, SkyController sky) {
    final dt = sky.dt;
    final day = sky.day > .5;
    _glow += (math.min(1, _name.length / 6) - _glow) * math.min(1, .1 * dt);
    for (var i = 0; i < _sat.length; i++) {
      final s = _sat[i];
      s[2] += ((i <= _strength && _strength > 0 ? 1 : 0) - s[2]) * math.min(1, .12 * dt);
    }
    final c = sky.at(_cx, _cy);
    final line = Paint()..strokeWidth = 1.3;
    final lineColor = day ? Sky.dayStar : Sky.soft;
    for (var i = 1; i < _sat.length; i++) {
      final s = _sat[i], a = _sat[i - 1];
      if (s[2] < .05) continue;
      canvas.drawLine(sky.at(a[0], a[1]), sky.at(a[0] + (s[0] - a[0]) * s[2], a[1] + (s[1] - a[1]) * s[2]),
          line..color = lineColor.withValues(alpha: s[2] * .7));
    }
    for (final s in _sat) {
      if (_strength > 0 && s[2] > .05) {
        canvas.drawLine(c, sky.at(s[0], s[1]), line..color = lineColor.withValues(alpha: s[2] * .25));
      }
    }
    for (final s in _sat) {
      final p = sky.at(s[0], s[1]);
      drawStar(canvas, p.dx, p.dy, 1 + s[2] * 2.2, .3 + s[2] * .7, day: sky.day);
    }
    if (_nova > 0) {
      _nova += .02 * dt;
      _ring += 7 * dt;
      final a = math.max(0.0, 1 - _ring / 500);
      canvas.drawCircle(
          c,
          _ring * sky.s,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = const Color(0xFFE8FFF6).withValues(alpha: a));
      final flash = math.max(0.0, .6 - _ring / 400);
      if (flash > 0) canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFE8FFF6).withValues(alpha: flash));
    }
    final pulse = math.sin(sky.t * 2.4) * .5;
    drawStar(canvas, c.dx, c.dy, 3 + _glow * 4 + pulse + (_nova > 0 ? math.min(6, _nova * 4) : 0), 1, day: sky.day);
    final label = sky.at(_cx, _cy + 58);
    if (_name.isNotEmpty) {
      drawSkyText(canvas, _name, label, Sky.body2(size: 18, weight: FontWeight.w700, color: day ? Sky.dayText : Sky.text),
          align: TextAlign.center, alpha: .9, maxWidth: size.width - 40);
    } else {
      drawSkyText(canvas, 'your star', label, Sky.body2(size: 13, color: day ? Sky.dayMuted : Sky.muted),
          align: TextAlign.center, alpha: .7);
    }
  }

  void _toLogin() => context.canPop() ? context.pop() : context.go(AppRoutes.login);

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return BlocConsumer<RegisterCubit, RegisterState>(
      listenWhen: (a, b) => a.status != b.status,
      listener: (context, state) {
        if (state.status == FormStatus.success) _novaBurst();
        if (state.status == FormStatus.failure) setState(() => _shake++);
      },
      builder: (context, state) {
        return AuthLayout(
          controller: _sky,
          layers: [_paint],
          top: 300,
          onBack: _toLogin,
          children: [
            const SkyHeading(before: 'Name your ', accent: 'star.', size: 44),
            const SizedBox(height: 8),
            Text('A strong password draws its constellation.', style: Sky.body2(size: 14, color: tokens.muted)),
            const SizedBox(height: 24),
            Shake(
              trigger: _shake,
              child: AutofillGroup(
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SkyField(
                        label: 'Username',
                        controller: _username,
                        hint: 'e.g. starry.nights',
                        helper: '3 to 30 characters: letters, numbers, dots and underscores',
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.newUsername],
                        maxLength: AuthRules.usernameMax,
                        validator: Validators.compose([
                          Validators.required('Choose a username'),
                          Validators.username(),
                        ]),
                        serverError: state.fieldError('username'),
                        onChanged: _nameChanged,
                      ),
                      const SizedBox(height: 12),
                      SkyField(
                        label: 'Email',
                        controller: _email,
                        hint: 'you@email.com',
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.email],
                        validator: Validators.compose([
                          Validators.required('Enter your email'),
                          Validators.email(),
                        ]),
                        serverError: state.fieldError('email'),
                        onChanged: _onEdited,
                      ),
                      const SizedBox(height: 12),
                      SkyField(
                        label: 'Password',
                        controller: _password,
                        hint: '${AuthRules.passwordMin}+ characters, mix it up',
                        obscureText: _obscured,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.newPassword],
                        maxLength: AuthRules.passwordMax,
                        validator: Validators.compose([
                          Validators.required('Choose a password'),
                          Validators.newPassword(),
                        ]),
                        serverError: state.fieldError('password'),
                        onChanged: _passwordChanged,
                        suffix: SkyEyeButton(obscured: _obscured, onPressed: () => setState(() => _obscured = !_obscured)),
                      ),
                      const SizedBox(height: 10),
                      ValueListenableBuilder<TextEditingValue>(
                        valueListenable: _password,
                        builder: (context, value, _) => PasswordStrengthMeter(password: value.text),
                      ),
                      const SizedBox(height: 12),
                      SkyField(
                        label: 'Confirm password',
                        controller: _confirm,
                        hint: 'Type it again',
                        obscureText: _obscured,
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.newPassword],
                        validator: Validators.compose([
                          Validators.required('Type your password again'),
                          Validators.matches(() => _password.text, "Passwords don't match"),
                        ]),
                        onSubmitted: (_) => _submit(),
                      ),
                      const SizedBox(height: 18),
                      if (state.blockedUntil != null) ...[
                        RateLimitNote(
                          message: state.error?.message ?? AppStrings.tooManyAttempts,
                          until: state.blockedUntil!,
                          onDone: context.read<RegisterCubit>().unblock,
                        ),
                        const SizedBox(height: 12),
                      ],
                      if (state.bannerMessage != null) ...[
                        SkyErrorNote(state.bannerMessage!),
                        const SizedBox(height: 12),
                      ],
                      SkyButton(label: 'Create my sky', loading: state.isSubmitting, onPressed: state.blockedUntil != null ? null : _submit),
                      const SizedBox(height: 14),
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 4,
                        children: [
                          Text('Have an account?', style: Sky.body2(size: 14, color: tokens.muted)),
                          SkyLink(label: 'Log in', onTap: _toLogin),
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
