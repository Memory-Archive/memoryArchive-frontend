import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/routing/app_routes.dart';
import '../../../../core/themes/app_palette.dart';
import '../../../../core/themes/app_spacing.dart';
import '../../../../core/themes/app_text_styles.dart';
import '../../../../core/validation/validators.dart';
import '../../../../core/widgets/accent_title.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/circle_icon_button.dart';
import '../../../../core/widgets/state_views.dart';
import '../../domain/entities/reset_token.dart';
import '../cubit/reset_password_cubit.dart';
import '../widgets/auth_result_panel.dart';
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
  bool _passwordObscured = true;
  bool _confirmObscured = true;

  bool get _hasLinkToken => (widget.token ?? '').trim().isNotEmpty;

  @override
  void dispose() {
    _link.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final token = _hasLinkToken ? widget.token!.trim() : ResetToken.parse(_link.text) ?? '';
    context.read<ResetPasswordCubit>().submit(token: token, password: _password.text);
  }

  void _onEdited(String _) => context.read<ResetPasswordCubit>().clearError();

  void _toLogin() => context.go(AppRoutes.login);

  void _requestNewLink() => context.go(AppRoutes.forgotPassword);

  void _onStateChanged(BuildContext context, ResetPasswordState state) {
    if (state.status == ResetPasswordStatus.success) {
      showAppSnackBar(context, 'Password changed. Log in with your new password.');
      _toLogin();
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Scaffold(
      body: SafeArea(
        child: BlocConsumer<ResetPasswordCubit, ResetPasswordState>(
          listenWhen: (previous, current) => previous.status != current.status,
          listener: _onStateChanged,
          builder: (context, state) {
            final showForm = state.status != ResetPasswordStatus.invalidLink &&
                state.status != ResetPasswordStatus.unavailable;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 14, 24, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: CircleIconButton(
                            icon: Icons.arrow_back_ios_new,
                            tooltip: 'Back to log in',
                            background: palette.card,
                            foreground: palette.ink,
                            onPressed: () => context.canPop() ? context.pop() : _toLogin(),
                          ),
                        ),
                        AppGap.h32,
                        switch (state.status) {
                          ResetPasswordStatus.invalidLink => AuthResultPanel(
                              icon: Icons.link_off_outlined,
                              title: "This link doesn't work",
                              message: 'Reset links work once, for 30 minutes, and only the newest '
                                  'one you asked for. This one has expired, was already used or '
                                  "isn't valid. Ask for a new link to try again.",
                              actions: [
                                AppButton(label: 'Request a new link', onPressed: _requestNewLink),
                                AppButton(
                                  label: 'Back to log in',
                                  variant: AppButtonVariant.text,
                                  onPressed: _toLogin,
                                ),
                              ],
                            ),
                          ResetPasswordStatus.unavailable => AuthResultPanel(
                              icon: Icons.schedule_outlined,
                              title: 'Not available yet',
                              message:
                                  "Password reset isn't switched on for this server yet. If you remember your password, go back and log in.",
                              actions: [AppButton(label: 'Back to log in', onPressed: _toLogin)],
                            ),
                          _ => _buildForm(context, state),
                        },
                      ],
                    ),
                  ),
                ),
                if (showForm)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                    child: AppButton(
                      label: 'Save new password',
                      isLoading: state.isSubmitting || state.status == ResetPasswordStatus.success,
                      onPressed: _submit,
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildForm(BuildContext context, ResetPasswordState state) {
    final palette = context.palette;
    return AutofillGroup(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AuthIconTile(icon: Icons.key_outlined),
            AppGap.h24,
            AccentTitle(before: 'Choose a new ', accent: 'password', size: 32, color: palette.ink),
            AppGap.h10,
            Text(
              "You'll use it the next time you log in, on every device.",
              style: AppTextStyles.body(color: palette.muted, height: 1.45),
            ),
            AppGap.h24,
            if (!_hasLinkToken) ...[
              AppTextField(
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
              AppGap.h16,
            ],
            AppTextField(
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
              suffix: PasswordVisibilityButton(
                obscured: _passwordObscured,
                onPressed: () => setState(() => _passwordObscured = !_passwordObscured),
              ),
            ),
            AppGap.h8,
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _password,
              builder: (context, value, _) => PasswordStrengthMeter(password: value.text),
            ),
            AppGap.h16,
            AppTextField(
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
              suffix: PasswordVisibilityButton(
                obscured: _confirmObscured,
                onPressed: () => setState(() => _confirmObscured = !_confirmObscured),
              ),
            ),
            AppGap.h12,
            ListenableBuilder(
              listenable: Listenable.merge([_password, _confirm]),
              builder: (context, _) {
                final length = _password.text.length;
                return Column(
                  children: [
                    RuleCheck(
                      text: 'At least ${AuthRules.passwordMin} characters',
                      met: length >= AuthRules.passwordMin && length <= AuthRules.passwordMax,
                    ),
                    AppGap.h6,
                    RuleCheck(
                      text: 'Both passwords match',
                      met: _password.text.isNotEmpty && _password.text == _confirm.text,
                    ),
                  ],
                );
              },
            ),
            if (state.bannerMessage != null) ...[
              AppGap.h16,
              FormErrorBanner(message: state.bannerMessage!),
            ],
          ],
        ),
      ),
    );
  }
}
