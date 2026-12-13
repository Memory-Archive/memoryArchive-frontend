// Renders every screen with the mock backend and checks that none throws.
// Run: flutter test test/smoke --dart-define=USE_MOCK=true
// Set SHOTS_DIR (a folder path) to also save a picture of each screen.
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
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _shotsDir = String.fromEnvironment('SHOTS_DIR');
const _fontsDir = String.fromEnvironment('FONTS_DIR');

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
    // google_fonts reads already-downloaded fonts from the app support folder.
    messenger.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (call) async {
      return _fontsDir.isEmpty ? Directory.systemTemp.path : _fontsDir;
    });
    GoogleFonts.config.allowRuntimeFetching = _fontsDir.isEmpty;
    SharedPreferences.setMockInitialValues({});
    await configureDependencies();
  });

  testWidgets('every screen renders with the mock backend', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const RepaintBoundary(key: ValueKey('smoke-root'), child: DawenhaApp()));
    final router = getIt<AppRouter>().router;

    // Splash, then onboarding (first run).
    await _wait(tester, 400);
    await _shot(tester, '01_splash');
    await _wait(tester, 2600);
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
      '22b_ai_chat': AppRoutes.aiChat,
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

    // Semantic chat (DAW-88): open it from Home, ask an example question,
    // get an answer with its memory card, and open the memory.
    router.go(AppRoutes.home);
    await _wait(tester, 1500);
    await tester.tap(find.text('✦ Ask'));
    await _wait(tester, 800);
    expect(router.state.matchedLocation, AppRoutes.aiChat);
    await tester.tap(find.text('When did I go to Dahab?'));
    await _wait(tester, 300);
    await _shot(tester, '31_ai_chat_typing');
    await _wait(tester, 1500);
    expect(find.text('Dahab with the cousins'), findsOneWidget);
    await _shot(tester, '32_ai_chat_answer');
    await tester.tap(find.text('Dahab with the cousins'));
    await _wait(tester, 1200);
    expect(router.state.matchedLocation, AppRoutes.memoryDetailsPath('mock-memory-4'));

    // Suggested for you (DAW-88): rate one, save one; it leaves the list.
    router.go(AppRoutes.places);
    await _wait(tester, 1800);
    await _shot(tester, '33_places_suggested');
    expect(find.text('Ras Mohammed'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Rate Ras Mohammed 4 of 5'));
    await _wait(tester, 600);
    await tester.tap(find.bySemanticsLabel('Save Ras Mohammed to Want to visit'));
    await _wait(tester, 1500);
    // The card left the strip, and the place is now on the carousel.
    expect(find.bySemanticsLabel('Save Ras Mohammed to Want to visit'), findsNothing);
    expect(find.text('Ras Mohammed'), findsOneWidget);
    await _shot(tester, '34_places_suggestion_saved');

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
