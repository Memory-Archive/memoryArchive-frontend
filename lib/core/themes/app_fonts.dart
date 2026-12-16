import 'package:flutter/foundation.dart';

/// Family names declared under `flutter: fonts:` in `pubspec.yaml`. The files
/// are in `assets/fonts/`, so no font is downloaded at runtime.
abstract final class AppFonts {
  static const String fraunces = 'Fraunces';
  static const String bricolageGrotesque = 'Bricolage Grotesque';
  static const String dmSans = 'DM Sans';
  static const String caveat = 'Caveat';
  static const String spaceGrotesk = 'Space Grotesk';

  /// For Arabic text (the splash title, and Arabic that people type).
  static const String notoSansArabic = 'Noto Sans Arabic';

  /// On the web, Flutter downloads a font from fonts.gstatic.com for any letter
  /// the app's fonts don't have. Pointing Arabic at the bundled font keeps that
  /// offline. Phones use their own system fonts for it, as before.
  ///
  /// The bundled `Roboto` needs nothing here: the web engine downloads Roboto
  /// only when the app doesn't ship a family with that name.
  static const List<String>? fallback = kIsWeb ? [notoSansArabic] : null;
}
