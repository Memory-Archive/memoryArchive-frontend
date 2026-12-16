import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_fonts.dart';

/// Fonts from the designs, bundled in `assets/fonts/` (see `pubspec.yaml`):
/// * Fraunces: headings
/// * Bricolage Grotesque: the green accent word in headings
/// * DM Sans: body text
/// * Caveat: handwritten captions
///
/// They ship with the app, so text looks the same with or without internet.
abstract final class AppTextStyles {
  static TextStyle display({double size = 32, Color color = AppColors.ink}) =>
      TextStyle(
        fontFamily: AppFonts.fraunces,
        fontFamilyFallback: AppFonts.fallback,
        fontSize: size,
        fontWeight: FontWeight.w700,
        height: 1.05,
        color: color,
      );

  static TextStyle accent({double size = 32, Color color = AppColors.green}) => TextStyle(
        fontFamily: AppFonts.bricolageGrotesque,
        fontFamilyFallback: AppFonts.fallback,
        fontSize: size,
        fontWeight: FontWeight.w800,
        height: 1.05,
        letterSpacing: size * -0.03,
        color: color,
      );

  static TextStyle body({
    double size = 15,
    FontWeight weight = FontWeight.w400,
    Color color = AppColors.ink,
    double? height,
  }) =>
      TextStyle(fontFamily: AppFonts.dmSans, fontFamilyFallback: AppFonts.fallback, fontSize: size, fontWeight: weight, color: color, height: height);

  static TextStyle label() => body(size: 14, weight: FontWeight.w700);

  static TextStyle button() => body(size: 16, weight: FontWeight.w700);

  static TextStyle eyebrow({Color color = AppColors.muted}) =>
      body(size: 12, weight: FontWeight.w700, color: color).copyWith(letterSpacing: 1.1);

  static TextStyle hand({double size = 22, Color color = AppColors.ink}) =>
      TextStyle(fontFamily: AppFonts.caveat, fontFamilyFallback: AppFonts.fallback, fontSize: size, fontWeight: FontWeight.w500, color: color, height: 1.1);
}
