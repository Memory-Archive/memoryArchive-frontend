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
import '../../domain/entities/reset_token.dart';
import '../cubit/reset_password_cubit.dart';
import '../widgets/auth_layout.dart';
import '../widgets/password_strength_meter.dart';

/// Reset password: choose a new password with the token from the email link.
///
/// The email links to `<PASSWORD_RESET_URL>?token=...`, which opens this
/// screen with [token]. Without a token (opened from "I have a reset link",
/// or a link without one) the screen asks the user to paste the link or code.
/// The token stays in memory only.
///
/// Above the form a padlock is drawn in stars. Each step of password
/// strength and the two passwords matching light one star of its shackle;
/// when all five are lit the keyhole glows.
class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key, this.token});

  final String? token;

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _link = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _sky = SkyController();
  bool _passwordObscured = true;
  bool _confirmObscured = true;
  int _shake = 0;

  // The padlock, in the 390 × 844 design frame.
  static const List<List<double>> _shackle = [
    [172, 146], [170, 116], [195, 98], [220, 116], [218, 146],
  ];
  static const List<List<double>> _body = [[160, 146], [230, 146], [230, 202], [160, 202]];
  static const double _keyX = Sky.designWidth / 2, _keyY = 172;
  final List<double> _lit = List.filled(5, 0);
  double _open = 0;
  int _steps = 0;

  bool get _hasLinkToken => (widget.token ?? '').trim().isNotEmpty;

  /// 0 to 5: password strength (0 to 4), plus one when both passwords match.
  int _progress() {
    final password = _password.text;
    if (password.isEmpty) return 0;
    final match = password == _confirm.text ? 1 : 0;
    return math.min(_shackle.length, passwordStrength(password) + match);
  }

  void _paint(Canvas canvas, Size size, SkyController sky) {
    final dt = sky.dt;
    final day = sky.day > .5;
    final lineColor = day ? Sky.dayStar : Sky.soft;
    final steps = _progress();
    if (steps > _steps) {
      final s = _shackle[steps - 1];
      sky.burst(sky.at(s[0], s[1]), 12, speed: 2.6);
    }
    _steps = steps;
    for (var i = 0; i < _lit.length; i++) {
      _lit[i] += ((i < steps ? 1 : 0) - _lit[i]) * math.min(1, .12 * dt);
    }
    final done = _lit.last;
    _open += ((steps == _shackle.length ? 1 : 0) - _open) * math.min(1, .08 * dt);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;

    // The body: a faint outline that firms up as the lock fills.
    final body = Path();
    for (var i = 0; i < _body.length; i++) {
      final p = sky.at(_body[i][0], _body[i][1]);
      i == 0 ? body.moveTo(p.dx, p.dy) : body.lineTo(p.dx, p.dy);
    }
    body.close();
    canvas.drawPath(body, line..color = lineColor.withValues(alpha: .3 + done * .4));
    for (final c in _body) {
      final p = sky.at(c[0], c[1]);
      drawStar(canvas, p.dx, p.dy, 1.4 + done, .45 + done * .5, day: sky.day);
    }

    // The shackle: lifts a little when every star is lit (unlocked).
    Offset at(int i) => sky.at(_shackle[i][0], _shackle[i][1] - (i == _shackle.length - 1 ? 0 : _open * 10));
    for (var i = 1; i < _shackle.length; i++) {
      final k = math.min(_lit[i - 1], _lit[i]);
      final a = at(i - 1), b = at(i);
      canvas.drawLine(a, Offset.lerp(a, b, k)!, line..color = lineColor.withValues(alpha: .15 + k * .55));
    }
    for (var i = 0; i < _shackle.length; i++) {
      final p = at(i);
      final twinkle = _lit[i] > .5 ? math.sin(sky.t * 3 + i) * .4 : 0.0;
      drawStar(canvas, p.dx, p.dy, 1.2 + _lit[i] * 2.4 + twinkle, .3 + _lit[i] * .7, day: sky.day);
    }

    // The keyhole glows once the password is ready.
    final key = sky.at(_keyX, _keyY);
    drawStar(canvas, key.dx, key.dy, 1.8 + done * (3 + math.sin(sky.t * 2.4) * .6), .4 + done * .6, day: sky.day);
  }

  @override
  void dispose() {
    _link.dispose();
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
    final token = _hasLinkToken ? widget.token!.trim() : ResetToken.parse(_link.text) ?? '';
    context.read<ResetPasswordCubit>().submit(token: token, password: _password.text);
  }

  void _onEdited(String _) => context.read<ResetPasswordCubit>().clearError();

  void _toLogin() => context.go(AppRoutes.login);

  void _requestNewLink() => context.go(AppRoutes.forgotPassword);

  void _onStateChanged(BuildContext context, ResetPasswordState state) {
    switch (state.status) {
      case ResetPasswordStatus.success:
        HapticFeedback.lightImpact();
        showSkyToast(context, 'Password changed. Log in with your new password.');
        _toLogin();
      case ResetPasswordStatus.failure:
        HapticFeedback.mediumImpact();
        setState(() => _shake++);
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ResetPasswordCubit, ResetPasswordState>(
      listenWhen: (previous, current) => previous.status != current.status,
      listener: _onStateChanged,
      builder: (context, state) {
        return AuthLayout(
          controller: _sky,
          layers: [_paint],
          top: 300,
          onBack: () => context.canPop() ? context.pop() : _toLogin(),
          maxWidth: authFormMaxWidth,
          children: switch (state.status) {
            ResetPasswordStatus.invalidLink => _buildResult(
                symbol: '✕',
                title: "This link doesn't work",
                message: 'Reset links work once, for 30 minutes, and only the newest one you '
                    "asked for. This one has expired, was already used or isn't valid. "
                    'Ask for a new link to try again.',
                action: 'Request a new link',
                onAction: _requestNewLink,
              ),
            ResetPasswordStatus.unavailable => _buildResult(
                title: 'Not available yet',
                message: 'Password reset is coming in the next version. If you remember your '
                    'password, go back and log in.',
              ),
            _ => _buildForm(context, state),
          },
        );
      },
    );
  }

  /// When the form can't be used: what happened and what to do, as the
  /// app's centred [SkyMessage], with the way back to Log in under it.
  List<Widget> _buildResult({
    required String title,
    required String message,
    String symbol = '✧',
    String? action,
    VoidCallback? onAction,
  }) {
    return [
      Rise(
        child: Semantics(
          liveRegion: true,
          child: SkyMessage(symbol: symbol, title: title, message: message, action: action, onAction: onAction),
        ),
      ),
      const SizedBox(height: 14),
      Center(child: SkyLink(label: 'Back to log in', onTap: _toLogin)),
    ];
  }

  List<Widget> _buildForm(BuildContext context, ResetPasswordState state) {
    final tokens = SkyTokens.of(context);
    return [
      const SkyHeading(before: 'Choose a new\n', accent: 'password.', size: 44),
      const SizedBox(height: 10),
      Text(
        "You'll use it the next time you log in, on every device.",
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
                if (!_hasLinkToken) ...[
                  SkyField(
                    label: 'Reset link or code',
                    controller: _link,
                    hint: 'Paste it from the email',
                    helper: 'Open the link in the email, or copy it and paste it here.',
                    keyboardType: TextInputType.url,
                    textInputAction: TextInputAction.next,
                    validator: Validators.compose([
                      Validators.required('Paste the link from the email'),
                      (value) => ResetToken.parse(value ?? '') == null
                          ? "This doesn't look like a reset link"
                          : null,
                    ]),
                    onChanged: _onEdited,
                  ),
                  const SizedBox(height: 12),
                ],
                SkyField(
                  label: 'New password',
                  controller: _password,
                  hint: 'Choose a password',
                  obscureText: _passwordObscured,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.newPassword],
                  maxLength: AuthRules.passwordMax,
                  validator: Validators.compose([
                    Validators.required('Choose a password'),
                    Validators.newPassword(),
                  ]),
                  serverError: state.fieldError('password'),
                  onChanged: _onEdited,
                  suffix: SkyEyeButton(
                    obscured: _passwordObscured,
                    onPressed: () => setState(() => _passwordObscured = !_passwordObscured),
                  ),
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
                  obscureText: _confirmObscured,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.newPassword],
                  validator: Validators.compose([
                    Validators.required('Type your password again'),
                    Validators.matches(() => _password.text, "Passwords don't match"),
                  ]),
                  onChanged: _onEdited,
                  onSubmitted: (_) => _submit(),
                  suffix: SkyEyeButton(
                    obscured: _confirmObscured,
                    onPressed: () => setState(() => _confirmObscured = !_confirmObscured),
                  ),
                ),
                const SizedBox(height: 12),
                ListenableBuilder(
                  listenable: Listenable.merge([_password, _confirm]),
                  builder: (context, _) {
                    final length = _password.text.length;
                    return Column(
                      children: [
                        _Check(
                          text: 'At least ${AuthRules.passwordMin} characters',
                          met: length >= AuthRules.passwordMin && length <= AuthRules.passwordMax,
                        ),
                        const SizedBox(height: 6),
                        _Check(
                          text: 'Both passwords match',
                          met: _password.text.isNotEmpty && _password.text == _confirm.text,
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 18),
                if (state.bannerMessage != null) ...[
                  SkyErrorNote(state.bannerMessage!),
                  const SizedBox(height: 12),
                ],
                SkyButton(
                  label: 'Save new password',
                  loading: state.isSubmitting || state.status == ResetPasswordStatus.success,
                  onPressed: _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    ];
  }
}

/// A rule with a star that lights up when it's met, like the strength bars.
class _Check extends StatelessWidget {
  const _Check({required this.text, required this.met});

  final String text;
  final bool met;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    final color = met ? tokens.accent : tokens.muted;
    return Semantics(
      label: '$text, ${met ? 'done' : 'not yet'}',
      excludeSemantics: true,
      child: Row(
        children: [
          SizedBox(
            width: 18,
            child: AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 250),
              style: Sky.body2(size: 14, color: color).copyWith(
                shadows: met && !tokens.day ? const [Shadow(color: Sky.glow, blurRadius: 10)] : null,
              ),
              child: Text(met ? '✦' : '✧', textAlign: TextAlign.center),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: Sky.body2(size: 13, color: color))),
        ],
      ),
    );
  }
}
