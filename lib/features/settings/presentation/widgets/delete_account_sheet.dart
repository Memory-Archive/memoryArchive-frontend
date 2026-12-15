import 'package:flutter/material.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/networking/api_error.dart';
import '../../../../core/networking/api_result.dart';
import '../../../../core/security/app_lock_service.dart';
import '../../../../core/sky/sky_theme.dart';
import '../../../../core/sky/sky_widgets.dart';
import '../../../../core/validation/validators.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../auth/domain/repositories/auth_repository.dart';
import '../../../memories/data/local/memory_drafts_store.dart';
import '../../../profile/domain/repositories/profile_repository.dart';

/// Delete account (`DELETE /users/me`, DAW-51). Asks for the password, which
/// the backend checks. On success the phone forgets everything about the
/// account (app lock PIN, drafts, tokens) and the router opens the logged-out
/// screens by itself.
Future<void> showDeleteAccountSheet(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const _DeleteAccountSheet(),
    );

class _DeleteAccountSheet extends StatefulWidget {
  const _DeleteAccountSheet();

  @override
  State<_DeleteAccountSheet> createState() => _DeleteAccountSheetState();
}

class _DeleteAccountSheetState extends State<_DeleteAccountSheet> {
  static const _danger = Color(0xFFFF8F8F);

  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  bool _obscured = true;
  bool _deleting = false;
  ApiError? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_deleting || !(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _deleting = true;
      _error = null;
    });
    final result = await getIt<ProfileRepository>().deleteAccount(password: _password.text);
    if (!mounted) return;
    switch (result) {
      case ApiSuccess():
        Navigator.of(context).pop();
        // The account is gone on the server; clear what this phone kept for
        // it. Logging out moves the router to the logged-out screens.
        await getIt<AppLockService>().disable();
        await getIt<MemoryDraftsStore>().clear();
        await getIt<AuthRepository>().logout();
      case ApiFailure(:final error):
        setState(() {
          _deleting = false;
          _error = error;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Delete account', style: Sky.heading(size: 26, color: tokens.fg)),
            const SizedBox(height: 8),
            Text(
              'Your account, memories, places and photos will be deleted and every device will be logged out. '
              "This can't be undone.",
              style: Sky.body2(size: 14, color: tokens.body, height: 1.45),
            ),
            const SizedBox(height: 16),
            SkyField(
              label: 'Password',
              controller: _password,
              obscureText: _obscured,
              suffix: PasswordVisibilityButton(
                obscured: _obscured,
                onPressed: () => setState(() => _obscured = !_obscured),
              ),
              autofillHints: const [AutofillHints.password],
              validator: Validators.required('Enter your password to confirm'),
              serverError: _error?.messageFor('password'),
            ),
            if (_error != null && _error!.fieldErrors.isEmpty) ...[
              const SizedBox(height: 16),
              SkyErrorNote(_error!.message),
            ],
            const SizedBox(height: 20),
            GhostButton(
              label: _deleting ? 'Deleting…' : 'Delete my account',
              expand: true,
              height: 54,
              fontSize: 16,
              color: _danger,
              borderColor: const Color.fromRGBO(255, 140, 140, .5),
              onPressed: _deleting ? null : _submit,
            ),
          ],
        ),
      ),
    );
  }
}
