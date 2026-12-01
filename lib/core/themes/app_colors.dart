import 'package:flutter/material.dart';

/// Colours from the App Screens designs (forest green and cream).
///
/// These are the light colours. Screens that also have a dark version read
/// colours from `context.palette` (see `app_palette.dart`) instead.
abstract final class AppColors {
  static const Color green = Color(0xFF2F5D50);
  static const Color greenDark = Color(0xFF1F3D35);
  static const Color mint = Color(0xFFDCE7E1);
  static const Color mintStrong = Color(0xFFBFD8CB);

  static const Color background = Color(0xFFF3EEE7);
  static const Color card = Color(0xFFFBF9F6);
  static const Color sand = Color(0xFFE9E2D8);
  static const Color line = Color(0xFFE4DCD3);
  static const Color placeholder = Color(0xFFD6CCBF);

  static const Color ink = Color(0xFF1A1716);
  static const Color muted = Color(0xFF5E564B);
  static const Color hint = Color(0xFF8A8178);

  static const Color error = Color(0xFF9B2C22);
  static const Color errorBackground = Color(0xFFF4E3DF);

  /// Text and icons on green buttons.
  static const Color onGreen = card;

  // Dark mode (from the "Home · dark mode" design).
  static const Color darkBackground = Color(0xFF141211);
  static const Color darkCard = Color(0xFF262321);
  static const Color darkLine = Color(0xFF3A3532);
  static const Color darkInk = Color(0xFFF3EEE7);
  static const Color darkMuted = Color(0xFFA89F94);
  static const Color darkAccent = Color(0xFF8CC2AC);
  static const Color darkAccentSoft = Color(0xFF2F4A41);
}
