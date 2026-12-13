import 'package:flutter/material.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/networking/api_error.dart';
import '../../../../core/networking/api_result.dart';
import '../../../../core/sky/sky_theme.dart';
import '../../../../core/sky/sky_widgets.dart';
import '../../../../core/validation/validators.dart';
import '../../../../core/widgets/app_text_field.dart';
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
        Navigator.of(context).pop();
        showSkyToast(context, 'Password changed. Your other devices were logged out.');
      case ApiFailure(:final error):
        setState(() {
          _saving = false;
          _error = error;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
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
            Text('Change password', style: Sky.heading(size: 26, color: tokens.fg)),
            const SizedBox(height: 16),
            SkyField(
              label: 'Current password',
              controller: _current,
              obscureText: _obscured,
              suffix: eye,
              autofillHints: const [AutofillHints.password],
              validator: Validators.required('Enter your current password'),
              serverError: _error?.messageFor('currentPassword'),
            ),
            const SizedBox(height: 16),
            SkyField(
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
              const SizedBox(height: 16),
              SkyErrorNote(_error!.isNotImplemented ? "Changing your password isn't on the server yet." : _error!.message),
            ],
            const SizedBox(height: 20),
            SkyButton(label: 'Change password', loading: _saving, onPressed: _submit),
          ],
        ),
      ),
    );
  }
}
