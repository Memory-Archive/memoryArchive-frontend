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

  @override
  void dispose() {
    _sky.dispose();
    super.dispose();
  }

  Future<void> _onKey(String d) async {
    if (_checking) return;
    final pin = _stars.press(d, _sky);
    if (_error != null && d != '⌫') setState(() => _error = null);
    if (pin == null) return;
    _checking = true;
    final lock = getIt<AppLockService>();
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
    await getIt<AppLockService>().disable();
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
        footer: SkyLink(label: 'Forgot PIN? Log in with your password', onTap: _forgot, size: 14),
      ),
    );
  }
}
