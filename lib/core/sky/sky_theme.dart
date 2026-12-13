import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Colours and type of the constellation design (`ui-designs` repo).
///
/// Night sky is dark mode and Day sky is light mode. Read the colours that
/// change with the mode through [SkyTokens.of].
abstract final class Sky {
  // Night sky.
  static const Color bg = Color(0xFF060914);
  static const Color bgMid = Color(0xFF0A1424);
  static const Color bgGlow = Color(0xFF123A33);
  static const Color mint = Color(0xFF6EF0C2);
  static const Color glow = Color(0xFF2FE0A0);
  static const Color text = Color(0xFFE8F4EF);
  static const Color muted = Color(0xFF8FA6A0);
  static const Color soft = Color(0xFF9FF2CF);
  static const Color softer = Color(0xFFB9FFE4);
  static const Color body = Color(0xFFC7D6D1);
  static const Color onMint = Color(0xFF06110D);
  static const Color card = Color(0xCC0D161E); // rgba(13,22,30,.8)
  static const Color error = Color(0xFFFF9B9B);
  static const Color gold = Color(0xFFFFD36E);
  static const Color goldSoft = Color(0xFFFFE9A8);
  static const Color warm = Color(0xFFFFC98A);

  // Day sky.
  static const Color dayBgGlow = Color(0xFFCDF5E6);
  static const Color dayBgMid = Color(0xFFE3EEFA);
  static const Color dayBg = Color(0xFFF1F6F8);
  static const Color dayText = Color(0xFF12201C);
  static const Color dayMuted = Color(0xFF5F716B);
  static const Color dayAccent = Color(0xFF127A58);
  static const Color dayStar = Color(0xFF1FA57A);

  /// The 390 × 844 frame the designs are drawn on.
  static const double designWidth = 390;
  static const double designHeight = 844;

  static TextStyle heading({double size = 40, Color? color, double height = .95}) => _font(
        'Bricolage Grotesque',
        TextStyle(
          fontSize: size,
          fontWeight: FontWeight.w800,
          letterSpacing: -.04 * size,
          height: height,
          color: color,
        ),
      );

  static TextStyle body2({
    double size = 15,
    FontWeight weight = FontWeight.w500,
    Color? color,
    double? height,
    double letterSpacing = 0,
  }) =>
      _font(
        'Space Grotesk',
        TextStyle(fontSize: size, fontWeight: weight, color: color, height: height, letterSpacing: letterSpacing),
      );

  /// Small uppercase label above fields and sections (`.lab`).
  static TextStyle label({Color? color, double size = 12}) =>
      body2(size: size, weight: FontWeight.w500, color: color, letterSpacing: .12 * size);

  /// Google Fonts loads the font on first use. If it can't (offline, or in
  /// widget tests) it falls back to the platform font instead of throwing.
  static TextStyle _font(String family, TextStyle style) {
    try {
      return GoogleFonts.getFont(family, textStyle: style);
    } catch (_) {
      return style;
    }
  }
}

/// The colours that differ between Night sky and Day sky.
@immutable
class SkyTokens {
  const SkyTokens._({
    required this.day,
    required this.fg,
    required this.muted,
    required this.body,
    required this.accent,
    required this.card,
    required this.cardBorder,
    required this.field,
    required this.fieldBorder,
    required this.chip,
    required this.chipBorder,
    required this.nav,
    required this.navBorder,
    required this.star,
  });

  static const SkyTokens night = SkyTokens._(
    day: false,
    fg: Sky.text,
    muted: Sky.muted,
    body: Sky.body,
    accent: Sky.mint,
    card: Sky.card,
    cardBorder: Color(0x386EF0C2),
    field: Color(0xB80D161E),
    fieldBorder: Color(0x406EF0C2),
    chip: Color(0x12FFFFFF),
    chipBorder: Color(0x1FFFFFFF),
    nav: Color(0xD10E1622),
    navBorder: Color(0x336EF0C2),
    star: Colors.white,
  );

  static const SkyTokens daylight = SkyTokens._(
    day: true,
    fg: Sky.dayText,
    muted: Sky.dayMuted,
    body: Color(0xFF34463F),
    accent: Sky.dayAccent,
    card: Color(0xBFFFFFFF),
    cardBorder: Color(0x4D1FA57A),
    field: Color(0xCCFFFFFF),
    fieldBorder: Color(0x591FA57A),
    chip: Color(0x99FFFFFF),
    chipBorder: Color(0x401FA57A),
    nav: Color(0xCCFFFFFF),
    navBorder: Color(0x401FA57A),
    star: Sky.dayStar,
  );

  final bool day;
  final Color fg;
  final Color muted;
  final Color body;

  /// Mint at night, deep green by day.
  final Color accent;
  final Color card;
  final Color cardBorder;
  final Color field;
  final Color fieldBorder;
  final Color chip;
  final Color chipBorder;
  final Color nav;
  final Color navBorder;
  final Color star;

  static SkyTokens of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? night : daylight;
}
