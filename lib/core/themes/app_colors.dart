import 'package:flutter/material.dart';

/// Colours from the App Screens designs (forest green and cream).
///
/// These are the light colours. Screens that also have a dark version read
/// colours from `context.palette` (see `app_palette.dart`) instead.
abstract final class AppColors {
  static const Color green = Color(0xFF127A58);
  static const Color greenDark = Color(0xFF0E5A41);
  static const Color mint = Color(0xFFD8F5EA);
  static const Color mintStrong = Color(0xFFB9F0DA);

  static const Color background = Color(0xFFF1F6F8);
  static const Color card = Color(0xFFFFFFFF);
  static const Color sand = Color(0xFFE3EEFA);
  static const Color line = Color(0xFFCFE3DB);
  static const Color placeholder = Color(0xFFC9DCD5);

  static const Color ink = Color(0xFF12201C);
  static const Color muted = Color(0xFF5F716B);
  static const Color hint = Color(0xFF7C8C86);

  static const Color error = Color(0xFFC0392B);
  static const Color errorBackground = Color(0xFFFBE6E3);

  /// Text and icons on green buttons.
  static const Color onGreen = card;

  // Dark mode (from the "Home · dark mode" design).
  static const Color darkBackground = Color(0xFF060914);
  static const Color darkCard = Color(0xFF0D161E);
  static const Color darkLine = Color(0xFF1C3A33);
  static const Color darkInk = Color(0xFFE8F4EF);
  static const Color darkMuted = Color(0xFF8FA6A0);
  static const Color darkAccent = Color(0xFF6EF0C2);
  static const Color darkAccentSoft = Color(0xFF14352C);
}
