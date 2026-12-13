import 'dart:async';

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
import '../cubit/forgot_password_cubit.dart';
import '../widgets/auth_result_panel.dart';

/// Forgot password. Calls `POST /auth/forgot-password`, then shows "Check
/// your inbox". That state looks the same for every email, so the screen
/// never tells whether an email has an account. A backend without password
/// reset answers 501, and the screen says it isn't available yet.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  /// Wait before "Send again" works. The backend allows 5 requests per 15
  /// minutes from one network.
  static const Duration resendCooldown = Duration(seconds: 60);

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    context.read<ForgotPasswordCubit>().submit(_email.text);
  }

  void _back() => context.canPop() ? context.pop() : context.go(AppRoutes.login);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: BlocBuilder<ForgotPasswordCubit, ForgotPasswordState>(
          builder: (context, state) {
            final showForm = !state.hasSent && state.status != ForgotPasswordStatus.unavailable;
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
                            background: context.palette.card,
                            foreground: context.palette.ink,
                            onPressed: _back,
                          ),
                        ),
                        AppGap.h32,
                        if (state.status == ForgotPasswordStatus.unavailable)
                          AuthResultPanel(
                            icon: Icons.schedule_outlined,
                            title: 'Not available yet',
                            message:
                                "Password reset isn't switched on for this server yet. If you remember your password, go back and log in.",
                            actions: [AppButton(label: 'Back to log in', onPressed: _back)],
                          )
                        else if (state.hasSent)
                          _buildSent(context, state)
                        else
                          _buildForm(context, state),
                      ],
                    ),
                  ),
                ),
                if (showForm)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                    child: AppButton(
                      label: 'Send reset link',
                      isLoading: state.isSubmitting,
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

  Widget _buildForm(BuildContext context, ForgotPasswordState state) {
    final palette = context.palette;
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AuthIconTile(icon: Icons.lock_outline),
          AppGap.h24,
          AccentTitle(
            before: 'Locked out of your ',
            accent: 'memories',
            after: '?',
            size: 32,
            color: palette.ink,
          ),
          AppGap.h10,
          Text(
            "Enter the email you signed up with. We'll send a one-time link that works for 30 minutes.",
            style: AppTextStyles.body(color: palette.muted, height: 1.45),
          ),
          AppGap.h24,
          AppTextField(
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
          if (state.bannerMessage != null) ...[
            AppGap.h16,
            FormErrorBanner(message: state.bannerMessage!),
          ],
        ],
      ),
    );
  }

  Widget _buildSent(BuildContext context, ForgotPasswordState state) {
    final cubit = context.read<ForgotPasswordCubit>();
    return AuthResultPanel(
      icon: Icons.mark_email_read_outlined,
      title: 'Check your inbox',
      message: 'If an account exists for that email, we sent it a reset link. '
          'The link works once, for 30 minutes. Check your spam folder too.',
      banner: state.status == ForgotPasswordStatus.failure && state.error != null
          ? FormErrorBanner(message: state.error!.message)
          : null,
      actions: [
        AppButton(label: 'Back to log in', onPressed: _back),
        // A new key on every send restarts the countdown.
        _SendAgainButton(
          key: ValueKey(state.sentCount),
          isLoading: state.isSubmitting,
          onPressed: cubit.resend,
        ),
        AppButton(
          label: 'I have a reset link',
          variant: AppButtonVariant.text,
          onPressed: () => context.push(AppRoutes.resetPassword),
        ),
      ],
    );
  }
}

/// "Send again", disabled for [ForgotPasswordScreen.resendCooldown] after
/// each send.
class _SendAgainButton extends StatefulWidget {
  const _SendAgainButton({super.key, required this.isLoading, required this.onPressed});

  final bool isLoading;
  final VoidCallback onPressed;

  @override
  State<_SendAgainButton> createState() => _SendAgainButtonState();
}

class _SendAgainButtonState extends State<_SendAgainButton> {
  late int _secondsLeft = ForgotPasswordScreen.resendCooldown.inSeconds;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() => _secondsLeft--);
      if (_secondsLeft <= 0) timer.cancel();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final waiting = _secondsLeft > 0;
    return AppButton(
      label: waiting ? 'Send again in $_secondsLeft s' : 'Send again',
      variant: AppButtonVariant.text,
      isLoading: widget.isLoading,
      onPressed: waiting ? null : widget.onPressed,
    );
  }
}
