import 'package:flutter/material.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/networking/api_error.dart';
import '../../../../core/networking/api_result.dart';
import '../../../../core/themes/app_palette.dart';
import '../../../../core/themes/app_spacing.dart';
import '../../../../core/themes/app_text_styles.dart';
import '../../../../core/validation/validators.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../profile/domain/repositories/profile_repository.dart';

/// Change password (`PATCH /users/me/password`, 501 on the backend for now).
Future<void> showChangePasswordSheet(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const _ChangePasswordSheet(),
    );

class _ChangePasswordSheet extends StatefulWidget {
  const _ChangePasswordSheet();

  @override
  State<_ChangePasswordSheet> createState() => _ChangePasswordSheetState();
}

class _ChangePasswordSheetState extends State<_ChangePasswordSheet> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _new = TextEditingController();
  bool _obscured = true;
  bool _saving = false;
  ApiError? _error;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final result = await getIt<ProfileRepository>().changePassword(
      currentPassword: _current.text,
      newPassword: _new.text,
    );
    if (!mounted) return;
    switch (result) {
      case ApiSuccess():
        // Read the messenger before the sheet closes (its context goes away).
        final messenger = ScaffoldMessenger.of(context);
        Navigator.of(context).pop();
        messenger.showSnackBar(
          const SnackBar(content: Text('Password changed. Your other devices were logged out.')),
        );
      case ApiFailure(:final error):
        setState(() {
          _saving = false;
          _error = error;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final eye = PasswordVisibilityButton(
      obscured: _obscured,
      plural: true,
      onPressed: () => setState(() => _obscured = !_obscured),
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Change password', style: AppTextStyles.display(size: 22, color: palette.ink)),
            AppGap.h16,
            AppTextField(
              label: 'Current password',
              controller: _current,
              obscureText: _obscured,
              suffix: eye,
              autofillHints: const [AutofillHints.password],
              validator: Validators.required('Enter your current password'),
              serverError: _error?.messageFor('currentPassword'),
            ),
            AppGap.h16,
            AppTextField(
              label: 'New password',
              controller: _new,
              obscureText: _obscured,
              helper: 'At least 8 characters',
              autofillHints: const [AutofillHints.newPassword],
              validator: Validators.compose([
                Validators.required('Choose a new password'),
                Validators.newPassword(),
                (value) => value == _current.text ? 'Use a different password from the current one' : null,
              ]),
              serverError: _error?.messageFor('newPassword'),
            ),
            if (_error != null && _error!.fieldErrors.isEmpty) ...[
              AppGap.h16,
              _error!.isNotImplemented
                  ? const ComingSoonNote(message: "Changing your password isn't on the server yet.")
                  : FormErrorBanner(message: _error!.message),
            ],
            AppGap.h20,
            AppButton(label: 'Change password', isLoading: _saving, onPressed: _submit),
          ],
        ),
      ),
    );
  }
}
