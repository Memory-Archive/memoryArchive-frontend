import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/security/app_lock_service.dart';
import '../../../../core/sky/sky_page.dart';
import '../../../../core/sky/sky_scene.dart';
import '../../../../core/sky/sky_widgets.dart';
import '../widgets/pin_pad.dart';

/// Set or change the app lock PIN (from Settings): light 4 stars, then light
/// them again. The PIN stays on this phone.
class AppLockScreen extends StatefulWidget {
  const AppLockScreen({super.key});

  @override
  State<AppLockScreen> createState() => _AppLockScreenState();
}

class _AppLockScreenState extends State<AppLockScreen> {
  final _sky = SkyController();
  final _stars = PinStars(length: AppLockService.pinLength);
  String? _first;
  String? _error;
  int _shake = 0;
  bool _busy = false;

  @override
  void dispose() {
    _sky.dispose();
    super.dispose();
  }

  Future<void> _onKey(String d) async {
    if (_busy) return;
    final pin = _stars.press(d, _sky);
    if (_error != null && d != '⌫') setState(() => _error = null);
    if (pin == null) return;
    if (_first == null) {
      _stars.success(_sky);
      await Future<void>.delayed(const Duration(milliseconds: 350));
      if (!mounted) return;
      _stars.clear();
      setState(() => _first = pin);
      return;
    }
    if (pin != _first) {
      _stars.fail();
      setState(() {
        _first = null;
        _error = "The PINs didn't match. Start again.";
        _shake++;
      });
      return;
    }
    _busy = true;
    _stars.success(_sky);
    await getIt<AppLockService>().setPin(pin);
    if (!mounted) return;
    showSkyToast(context, 'App lock is on.');
    await _sky.playWarp();
    if (!mounted) return;
    context.canPop() ? context.pop() : context.go(AppRoutes.settings);
  }

  @override
  Widget build(BuildContext context) {
    final changing = getIt<AppLockService>().isEnabled;
    return SkyPage(
      controller: _sky,
      layers: [_stars.paint],
      child: PinLockLayout(
        leading: GhostButton.round(
          symbol: '←',
          tooltip: 'Back',
          onPressed: () => context.canPop() ? context.pop() : context.go(AppRoutes.settings),
        ),
        kicker: changing ? 'CHANGE PIN' : 'APP LOCK',
        headingBefore: _first == null ? 'Choose your ' : 'Light them ',
        headingAccent: _first == null ? '${AppLockService.pinLength} stars' : 'again',
        message: _error ?? (_first == null ? 'Pick a ${AppLockService.pinLength}-digit PIN. It stays on this phone.' : 'Type the same PIN once more.'),
        error: _error != null,
        shake: _shake,
        onKey: _onKey,
        keypadEnabled: !_busy,
      ),
    );
  }
}
