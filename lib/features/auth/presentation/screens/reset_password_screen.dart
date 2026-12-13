import 'package:flutter/material.dart';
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

  bool get _hasLinkToken => (widget.token ?? '').trim().isNotEmpty;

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
        showSkyToast(context, 'Password changed. Log in with your new password.');
        _toLogin();
      case ResetPasswordStatus.failure:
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
          layers: const [],
          top: 200,
          onBack: () => context.canPop() ? context.pop() : _toLogin(),
          children: switch (state.status) {
            ResetPasswordStatus.invalidLink => [
                _ResultCard(
                  title: "This link doesn't work",
                  message: 'Reset links work once, for 30 minutes, and only the newest one you '
                      "asked for. This one has expired, was already used or isn't valid. "
                      'Ask for a new link to try again.',
                  primaryLabel: 'Request a new link',
                  onPrimary: _requestNewLink,
                  onLogin: _toLogin,
                ),
              ],
            ResetPasswordStatus.unavailable => [
                _ResultCard(
                  title: 'Not available yet',
                  message: 'Password reset is coming in the next version. If you remember your '
                      'password, go back and log in.',
                  onLogin: _toLogin,
                ),
              ],
            _ => _buildForm(context, state),
          },
        );
      },
    );
  }

  List<Widget> _buildForm(BuildContext context, ResetPasswordState state) {
    final tokens = SkyTokens.of(context);
    return [
      const SkyHeading(before: 'Choose a new\n', accent: 'password.', size: 44),
      const SizedBox(height: 10),
      Text(
        "You'll use it the next time you log in, on every device.",
        style: Sky.body2(size: 15, color: tokens.muted, height: 1.5),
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
                  const SizedBox(height: 16),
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
                const SizedBox(height: 16),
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

/// A rule with a tick that lights up when it's met.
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
          Icon(met ? Icons.check_circle : Icons.check_circle_outline, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: Sky.body2(size: 13, color: color))),
        ],
      ),
    );
  }
}

/// The end state when the form can't be used: what happened and what to do.
class _ResultCard extends StatelessWidget {
  const _ResultCard({
    required this.title,
    required this.message,
    required this.onLogin,
    this.primaryLabel,
    this.onPrimary,
  });

  final String title;
  final String message;
  final String? primaryLabel;
  final VoidCallback? onPrimary;
  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return Rise(
      child: GlassCard(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              liveRegion: true,
              child: Text(title, style: Sky.body2(size: 18, weight: FontWeight.w700, color: tokens.fg)),
            ),
            const SizedBox(height: 6),
            Text(message, style: Sky.body2(size: 14, color: tokens.muted, height: 1.45)),
            const SizedBox(height: 16),
            if (primaryLabel != null && onPrimary != null) ...[
              SkyButton(label: primaryLabel!, onPressed: onPrimary),
              const SizedBox(height: 12),
            ],
            Align(
              alignment: Alignment.centerLeft,
              child: SkyLink(label: 'Back to log in', weight: FontWeight.w700, onTap: onLogin),
            ),
          ],
        ),
      ),
    );
  }
}
