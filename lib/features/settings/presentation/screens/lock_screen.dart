import 'package:flutter/material.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/security/app_lock_service.dart';
import '../../../../core/session/session_manager.dart';
import '../../../../core/sky/sky_page.dart';
import '../../../../core/sky/sky_scene.dart';
import '../../../../core/sky/sky_widgets.dart';
import '../../../auth/domain/repositories/auth_repository.dart';
import '../widgets/pin_pad.dart';

/// Shown by the router while the app is locked: "Light your 4 stars". A
/// correct PIN unlocks and the router returns to where the user was going.
/// "Forgot PIN?" logs out and turns the lock off.
///
/// With fingerprint / face unlock on, the system prompt opens by itself when
/// this screen appears (and when the app locks again while it's showing).
/// Cancel or failure leaves the PIN pad; "Use fingerprint / face" tries again.
class LockScreen extends StatefulWidget {
  const LockScreen({super.key});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  final _sky = SkyController();
  final _stars = PinStars(length: AppLockService.pinLength);
  String? _error;
  int _attempts = 0;
  int _shake = 0;
  bool _checking = false;
  final _lock = getIt<AppLockService>();

  @override
  void initState() {
    super.initState();
    _lock.addListener(_onLockChanged);
    // Wait for the first frame so the prompt opens over the lock screen.
    WidgetsBinding.instance.addPostFrameCallback((_) => _autoPrompt());
  }

  @override
  void dispose() {
    _lock.removeListener(_onLockChanged);
    _sky.dispose();
    super.dispose();
  }

  /// The app locked again (back after 30 s) while this screen was showing.
  void _onLockChanged() {
    if (mounted && _lock.isLocked) _autoPrompt();
  }

  Future<void> _autoPrompt() async {
    if (!mounted || !_lock.isBiometricEnabled) return;
    await _lock.autoUnlockWithBiometrics();
    if (mounted) setState(() {});
  }

  Future<void> _biometricAgain() async {
    if (_checking || _lock.isAuthenticating) return;
    final ok = await _lock.unlockWithBiometrics();
    if (!ok && mounted) setState(() => _error = 'Not recognised. Try again or enter your PIN.');
  }

  Future<void> _onKey(String d) async {
    if (_checking) return;
    final pin = _stars.press(d, _sky);
    if (_error != null && d != '⌫') setState(() => _error = null);
    if (pin == null) return;
    _checking = true;
    final lock = _lock;
    // Light the stars first; verify() unlocks and the router moves on.
    _stars.success(_sky);
    await Future<void>.delayed(const Duration(milliseconds: 250));
    final ok = await lock.verify(pin);
    _checking = false;
    if (ok || !mounted) return;
    _stars.fail();
    setState(() {
      _attempts++;
      _shake++;
      _error = _attempts >= 3 ? 'Not quite. Forgot it? Log in with your password below.' : 'Not quite. Try again.';
    });
  }

  Future<void> _forgot() async {
    await _lock.disable();
    await getIt<AuthRepository>().logout();
  }

  @override
  Widget build(BuildContext context) {
    final user = getIt<SessionManager>().user;
    final name = user?.firstName;
    return SkyPage(
      controller: _sky,
      layers: [_stars.paint],
      child: PinLockLayout(
        kicker: 'DAWENHA IS LOCKED',
        headingBefore: 'Light your ',
        headingAccent: '${AppLockService.pinLength} stars',
        message: _error ?? (name == null ? 'Enter your PIN' : 'Welcome back, $name. Enter your PIN'),
        error: _error != null,
        shake: _shake,
        onKey: _onKey,
        keypadEnabled: !_checking,
        footer: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_lock.isBiometricEnabled) ...[
              SkyLink(label: '◉  Use fingerprint / face', onTap: _biometricAgain, size: 15, weight: FontWeight.w700),
              const SizedBox(height: 14),
            ],
            SkyLink(label: 'Forgot PIN? Log in with your password', onTap: _forgot, size: 14),
          ],
        ),
      ),
    );
  }
}
