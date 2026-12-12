import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';
import 'app_palette.dart';
import 'app_spacing.dart';
import 'app_text_styles.dart';

abstract final class AppTheme {
  /// Space Grotesk, the body font of the constellation design. Falls back to
  /// the platform font when Google Fonts can't load it (tests, offline).
  static TextTheme _textTheme(TextTheme base) {
    try {
      return GoogleFonts.spaceGroteskTextTheme(base);
    } catch (_) {
      return base;
    }
  }

  static ThemeData get light => _build(Brightness.light, AppPalette.light);

  static ThemeData get dark => _build(Brightness.dark, AppPalette.dark);

  static ThemeData _build(Brightness brightness, AppPalette palette) {
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.green,
        brightness: brightness,
        primary: palette.accent,
        onPrimary: palette.onAccent,
        surface: palette.background,
        onSurface: palette.ink,
        error: AppColors.error,
      ),
      scaffoldBackgroundColor: palette.background,
    );

    OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.field),
          borderSide: BorderSide(color: color, width: width),
        );

    return base.copyWith(
      extensions: [palette],
      textTheme: _textTheme(base.textTheme).apply(
        bodyColor: palette.ink,
        displayColor: palette.ink,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.card,
        hintStyle: AppTextStyles.body(size: 16, color: AppColors.hint),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        border: border(palette.line, 1.5),
        enabledBorder: border(palette.line, 1.5),
        focusedBorder: border(palette.accent, 2),
        errorBorder: border(AppColors.error, 1.5),
        focusedErrorBorder: border(AppColors.error, 2),
        disabledBorder: border(palette.line, 1.5),
        errorStyle: AppTextStyles.body(size: 13, weight: FontWeight.w500, color: AppColors.error),
        errorMaxLines: 2,
        helperStyle: AppTextStyles.body(size: 12, color: palette.muted),
        helperMaxLines: 2,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: palette.accent,
        selectionHandleColor: palette.accent,
      ),
      dividerTheme: DividerThemeData(color: palette.line, thickness: 1, space: 1),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: palette.accent),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.background,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.sheet)),
        ),
      ),
      dialogTheme: DialogThemeData(backgroundColor: palette.card),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.ink,
        contentTextStyle: AppTextStyles.body(color: AppColors.card),
      ),
    );
  }
}
