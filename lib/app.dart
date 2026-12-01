import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'core/constants/app_strings.dart';
import 'core/di/injection.dart';
import 'core/preferences/theme_controller.dart';
import 'core/routing/app_router.dart';
import 'core/security/app_lock_service.dart';
import 'core/themes/app_theme.dart';

class DawenhaApp extends StatefulWidget {
  const DawenhaApp({super.key});

  @override
  State<DawenhaApp> createState() => _DawenhaAppState();
}

class _DawenhaAppState extends State<DawenhaApp> with WidgetsBindingObserver {
  final _lock = getIt<AppLockService>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Locks the app again after it was in the background for a while.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) _lock.onPaused();
    if (state == AppLifecycleState.resumed) _lock.onResumed();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: getIt<ThemeController>(),
      builder: (context, mode, _) => MaterialApp.router(
        title: AppStrings.appName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: mode,
        routerConfig: getIt<AppRouter>().router,
        scrollBehavior: const _AppScrollBehavior(),
      ),
    );
  }
}

/// Lets lists and page views be dragged with a mouse or trackpad too.
/// Flutter only allows touch dragging by default, so on Chrome the
/// onboarding pages couldn't be swiped.
class _AppScrollBehavior extends MaterialScrollBehavior {
  const _AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
      };
}
