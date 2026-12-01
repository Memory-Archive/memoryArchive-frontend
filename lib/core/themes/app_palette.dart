import 'package:flutter/material.dart';

import 'app_colors.dart';

/// The colours that change between light and dark mode.
///
/// Read them with `context.palette` in any screen that should follow the
/// Appearance setting:
/// ```dart
/// final palette = context.palette;
/// Container(color: palette.card, child: Text('Hi', style: TextStyle(color: palette.ink)));
/// ```
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.background,
    required this.card,
    required this.line,
    required this.ink,
    required this.muted,
    required this.accent,
    required this.accentSoft,
    required this.onAccent,
  });

  static const AppPalette light = AppPalette(
    background: AppColors.background,
    card: AppColors.card,
    line: AppColors.line,
    ink: AppColors.ink,
    muted: AppColors.muted,
    accent: AppColors.green,
    accentSoft: AppColors.mint,
    onAccent: AppColors.card,
  );

  static const AppPalette dark = AppPalette(
    background: AppColors.darkBackground,
    card: AppColors.darkCard,
    line: AppColors.darkLine,
    ink: AppColors.darkInk,
    muted: AppColors.darkMuted,
    accent: AppColors.darkAccent,
    accentSoft: AppColors.darkAccentSoft,
    onAccent: AppColors.darkBackground,
  );

  final Color background;
  final Color card;
  final Color line;
  final Color ink;
  final Color muted;

  /// Green in light mode, light green in dark mode.
  final Color accent;
  final Color accentSoft;
  final Color onAccent;

  @override
  AppPalette copyWith({
    Color? background,
    Color? card,
    Color? line,
    Color? ink,
    Color? muted,
    Color? accent,
    Color? accentSoft,
    Color? onAccent,
  }) =>
      AppPalette(
        background: background ?? this.background,
        card: card ?? this.card,
        line: line ?? this.line,
        ink: ink ?? this.ink,
        muted: muted ?? this.muted,
        accent: accent ?? this.accent,
        accentSoft: accentSoft ?? this.accentSoft,
        onAccent: onAccent ?? this.onAccent,
      );

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      background: Color.lerp(background, other.background, t)!,
      card: Color.lerp(card, other.card, t)!,
      line: Color.lerp(line, other.line, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
    );
  }
}

extension AppPaletteContext on BuildContext {
  AppPalette get palette => Theme.of(this).extension<AppPalette>() ?? AppPalette.light;
}
