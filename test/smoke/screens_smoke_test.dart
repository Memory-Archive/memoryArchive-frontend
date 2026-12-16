// Renders every screen with the mock backend and checks that none throws.
// Run: flutter test test/smoke --dart-define=USE_MOCK=true
// Set SHOTS_DIR (a folder path) to also save a picture of each screen, drawn
// with the fonts bundled in assets/fonts/.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dawenha/app.dart';
import 'package:dawenha/core/di/injection.dart';
import 'package:dawenha/core/routing/app_router.dart';
import 'package:dawenha/core/routing/app_routes.dart';
import 'package:dawenha/core/security/app_lock_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _shotsDir = String.fromEnvironment('SHOTS_DIR');

/// Widget tests draw every font as boxes. Load the app's bundled fonts so the
/// saved pictures look like the app.
Future<void> _loadBundledFonts() async {
  final manifest = jsonDecode(await rootBundle.loadString('FontManifest.json')) as List<dynamic>;
  for (final entry in manifest.cast<Map<String, dynamic>>()) {
    final loader = FontLoader(entry['family'] as String);
    for (final font in (entry['fonts'] as List<dynamic>).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

Future<void> _wait(WidgetTester tester, [int ms = 600]) async {
  for (var t = 0; t < ms; t += 50) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _shot(WidgetTester tester, String name) async {
  if (_shotsDir.isEmpty) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('smoke-root')));
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File('$_shotsDir/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final secure = <String, String>{};
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'), (call) async {
      final args = (call.arguments as Map?) ?? const {};
      final key = args['key'] as String?;
      switch (call.method) {
        case 'write':
          secure[key!] = args['value'] as String;
          return null;
        case 'read':
          return secure[key];
        case 'delete':
          secure.remove(key);
          return null;
        case 'deleteAll':
          secure.clear();
          return null;
        case 'readAll':
          return secure;
        case 'containsKey':
          return secure.containsKey(key);
      }
      return null;
    });
    if (_shotsDir.isNotEmpty) await _loadBundledFonts();
    SharedPreferences.setMockInitialValues({});
    await configureDependencies();
  });

  testWidgets('every screen renders with the mock backend', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const RepaintBoundary(key: ValueKey('smoke-root'), child: DawenhaApp()));
    final router = getIt<AppRouter>().router;

    // Splash: logged out, it waits for "Begin" or "I already have a sky".
    await _wait(tester, 400);
    await _shot(tester, '01_splash');
    await _wait(tester, 3400);
    expect(router.state.matchedLocation, AppRoutes.splash);
    await _shot(tester, '01b_splash_buttons');
    await tester.tap(find.text('Begin'));
    await _wait(tester, 800);
    expect(router.state.matchedLocation, AppRoutes.onboarding);
    await _shot(tester, '02_onboarding');
    await tester.dragFrom(const Offset(320, 420), const Offset(-260, 0));
    await _wait(tester, 800);
    await _shot(tester, '03_onboarding_2');

    router.go(AppRoutes.register);
    await _wait(tester);
    await _shot(tester, '05_register');
    router.go(AppRoutes.forgotPassword);
    await _wait(tester);
    await _shot(tester, '06_forgot_password');

    // Log in through the real form.
    router.go(AppRoutes.login);
    await _wait(tester);
    await _shot(tester, '04_login');
    final fields = find.byType(EditableText);
    await tester.enterText(fields.at(0), 'rama@example.com');
    await tester.enterText(fields.at(1), 'Password123');
    await _wait(tester, 300);
    await _shot(tester, '04b_login_typed');
    await tester.tap(find.text('Log in').last);
    await _wait(tester, 2500);
    expect(router.state.matchedLocation, AppRoutes.home);
    await _shot(tester, '07_home');
    await tester.dragFrom(const Offset(200, 420), const Offset(-120, 40));
    await _wait(tester, 400);
    await _shot(tester, '07b_home_dragged');

    final screens = <String, String>{
      '08_timeline': AppRoutes.timeline,
      '09_places': AppRoutes.places,
      '10_place_details': AppRoutes.placeDetailsPath('mock-saved-1'),
      '11_then_now': AppRoutes.thenNowPath('mock-saved-1'),
      '12_add_place': AppRoutes.addPlace,
      '13_edit_place': AppRoutes.editPlacePath('mock-saved-1'),
      '14_memory_details': AppRoutes.memoryDetailsPath('mock-memory-1'),
      '15_edit_memory': AppRoutes.editMemoryPath('mock-memory-1'),
      '16_new_memory': AppRoutes.createMemory,
      '17_profile': AppRoutes.profile,
      '18_edit_profile': AppRoutes.editProfile,
      '19_favourites': AppRoutes.favourites,
      '20_drafts': AppRoutes.drafts,
      '21_settings': AppRoutes.settings,
      '22_app_lock': AppRoutes.appLock,
    };
    for (final MapEntry(key: name, value: path) in screens.entries) {
      router.go(path);
      await _wait(tester, 1500);
      expect(router.state.matchedLocation, isNot(AppRoutes.login), reason: name);
      await _shot(tester, name);
    }

    // Settings: turn the sky to Day and look at a few screens in Day.
    router.go(AppRoutes.settings);
    await _wait(tester, 800);
    await tester.tap(find.text('Night sky'));
    await _wait(tester, 1500);
    await _shot(tester, '23_settings_day');
    router.go(AppRoutes.home);
    await _wait(tester, 1500);
    await _shot(tester, '24_home_day');
    router.go(AppRoutes.places);
    await _wait(tester, 1500);
    await _shot(tester, '25_places_day');
    router.go(AppRoutes.settings);
    await _wait(tester, 800);
    await tester.tap(find.text('Day sky'));
    await _wait(tester, 1200);

    // Places: filter to Want to go, then search.
    router.go(AppRoutes.places);
    await _wait(tester, 1200);
    await tester.tap(find.textContaining('Want to go'));
    await _wait(tester, 800);
    await _shot(tester, '26_places_want_to_go');
    await tester.tap(find.textContaining('All'));
    await _wait(tester, 600);
    await tester.enterText(find.byType(EditableText).first, 'Siwa');
    await _wait(tester, 800);
    await _shot(tester, '27_places_search');

    // Favourites: turn the ring.
    router.go(AppRoutes.favourites);
    await _wait(tester, 1200);
    await tester.dragFrom(const Offset(300, 300), const Offset(-150, 0));
    await _wait(tester, 1500);
    await _shot(tester, '28_favourites_turned');

    // App lock: choose 1234 twice, then the lock screen.
    router.go(AppRoutes.appLock);
    await _wait(tester, 800);
    for (final d in ['1', '2', '3']) {
      await tester.tap(find.text(d));
      await _wait(tester, 150);
    }
    await _shot(tester, '29_app_lock_three_lit');
    await tester.tap(find.text('4'));
    await _wait(tester, 800);
    await _shot(tester, '30_app_lock_again');
    for (final d in ['1', '2', '3', '4']) {
      await tester.tap(find.text(d));
      await _wait(tester, 150);
    }
    await _wait(tester, 2500);
    expect(getIt<AppLockService>().isEnabled, isTrue);
    // Away for longer than AppLockService.relockAfter, then back.
    getIt<AppLockService>().onPaused();
    await tester.runAsync(() => Future<void>.delayed(AppLockService.relockAfter + const Duration(seconds: 1)));
    getIt<AppLockService>().onResumed();
    await _wait(tester, 800);
    expect(router.state.matchedLocation, AppRoutes.lock);
    await _shot(tester, '31_lock_screen');
    for (final d in ['9', '9', '9', '9']) {
      await tester.tap(find.text(d));
      await _wait(tester, 150);
    }
    await _wait(tester, 800);
    await _shot(tester, '32_lock_wrong_pin');
    for (final d in ['1', '2', '3', '4']) {
      await tester.tap(find.text(d));
      await _wait(tester, 150);
    }
    await _wait(tester, 1200);
    expect(router.state.matchedLocation, isNot(AppRoutes.lock));

    // Log out: the stars fall, then Log in.
    router.go(AppRoutes.settings);
    await _wait(tester, 800);
    await tester.tap(find.text('Log out'));
    await _wait(tester, 900);
    await _shot(tester, '33_logging_out');
    await _wait(tester, 3000);
    expect(router.state.matchedLocation, AppRoutes.login);
  });
}
