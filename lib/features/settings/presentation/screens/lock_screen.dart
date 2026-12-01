import 'package:flutter/material.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/security/app_lock_service.dart';
import '../../../../core/session/session_manager.dart';
import '../../../../core/themes/app_colors.dart';
import '../../../../core/themes/app_palette.dart';
import '../../../../core/themes/app_spacing.dart';
import '../../../../core/themes/app_text_styles.dart';
import '../../../../core/widgets/accent_title.dart';
import '../../../auth/domain/repositories/auth_repository.dart';
import '../widgets/pin_pad.dart';

/// Shown by the router while the app is locked: "Welcome back, Sara" and the
/// PIN pad. A correct PIN unlocks and the router returns to where the user
/// was going. "Forgot PIN?" logs out and turns the lock off.
class LockScreen extends StatefulWidget {
  const LockScreen({super.key});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  String? _error;
  int _attempts = 0;

  Future<void> _onPin(String pin) async {
    final ok = await getIt<AppLockService>().verify(pin);
    if (ok || !mounted) return;
    setState(() {
      _attempts++;
      _error = _attempts >= 3
          ? 'Wrong PIN. Forgot it? Log in with your password below.'
          : 'Wrong PIN. Try again.';
    });
  }

  Future<void> _forgot() async {
    await getIt<AppLockService>().disable();
    await getIt<AuthRepository>().logout();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final user = getIt<SessionManager>().user;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
          child: Column(
            children: [
              const Spacer(),
              Container(
                width: 64,
                height: 64,
                alignment: Alignment.center,
                decoration: const BoxDecoration(color: AppColors.green, shape: BoxShape.circle),
                child: Text(user?.initial ?? '?', style: AppTextStyles.display(size: 28, color: AppColors.card)),
              ),
              AppGap.h12,
              AccentTitle(before: 'Welcome back, ', accent: user?.firstName ?? 'friend', size: 26, color: palette.ink),
              AppGap.h6,
              Text('Enter your PIN', style: AppTextStyles.body(size: 14, color: palette.muted)),
              AppGap.h24,
              PinPad(onCompleted: _onPin, error: _error),
              const Spacer(),
              TextButton(
                onPressed: _forgot,
                child: const Text('Forgot PIN? Log in with your password'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
