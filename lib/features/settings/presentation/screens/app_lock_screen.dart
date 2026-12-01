import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/security/app_lock_service.dart';
import '../../../../core/themes/app_palette.dart';
import '../../../../core/themes/app_spacing.dart';
import '../../../../core/themes/app_text_styles.dart';
import '../../../../core/widgets/screen_header.dart';
import '../../../../core/widgets/state_views.dart';
import '../widgets/pin_pad.dart';

/// Set or change the app lock PIN (from Settings). Asks for the PIN twice.
class AppLockScreen extends StatefulWidget {
  const AppLockScreen({super.key});

  @override
  State<AppLockScreen> createState() => _AppLockScreenState();
}

class _AppLockScreenState extends State<AppLockScreen> {
  String? _first;
  String? _error;

  Future<void> _onPin(String pin) async {
    if (_first == null) {
      setState(() {
        _first = pin;
        _error = null;
      });
      return;
    }
    if (pin != _first) {
      setState(() {
        _first = null;
        _error = "The PINs didn't match. Start again.";
      });
      return;
    }
    await getIt<AppLockService>().setPin(pin);
    if (!mounted) return;
    showAppSnackBar(context, 'App lock is on.');
    context.canPop() ? context.pop() : context.go(AppRoutes.settings);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final changing = getIt<AppLockService>().isEnabled;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          child: Column(
            children: [
              ScreenHeader(title: changing ? 'Change PIN' : 'App lock', fallbackRoute: AppRoutes.settings),
              const Spacer(),
              Text(
                _first == null ? 'Choose a ${AppLockService.pinLength}-digit PIN' : 'Type it again',
                style: AppTextStyles.display(size: 22, color: palette.ink),
              ),
              AppGap.h6,
              Text(
                'It stays on this phone only and is asked when the app opens.',
                textAlign: TextAlign.center,
                style: AppTextStyles.body(size: 14, color: palette.muted),
              ),
              AppGap.h24,
              PinPad(onCompleted: _onPin, error: _error),
              const Spacer(),
            ],
          ),
        ),
      ),
    );
  }
}
