import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/sky/sky_scene.dart';
import '../../../../core/sky/sky_theme.dart';
import '../../../../core/sky/sky_widgets.dart';

class _PinStar {
  _PinStar(this.x, this.y0) : y = y0;

  final double x, y0; // design frame
  double y, k = 0, vy = 0;
  bool fall = false;
}

/// The four stars of the App lock design ("Light your 4 stars"). Each digit
/// lights one star and links it to the one before; a wrong PIN makes them
/// fall. Painted on the screen's sky by [paint].
class PinStars {
  PinStars({this.length = 4})
      : _stars = [for (var i = 0; i < length; i++) _PinStar(105 + i * 60.0 * 4 / length, i.isEven ? 290 : 250)];

  final int length;
  final List<_PinStar> _stars;
  String pin = '';

  /// Adds or removes a digit (`⌫`). Returns the PIN once [length] digits are in.
  String? press(String d, SkyController sky) {
    if (d == '⌫') {
      if (pin.isNotEmpty) pin = pin.substring(0, pin.length - 1);
    } else if (pin.length < length) {
      pin += d;
      final s = _stars[pin.length - 1];
      sky.burst(sky.at(s.x, s.y), 14, speed: 3);
      HapticFeedback.selectionClick();
    }
    for (var i = 0; i < length; i++) {
      final s = _stars[i];
      if (!s.fall) s.k = i < pin.length ? 1 : 0;
    }
    return pin.length == length ? pin : null;
  }

  /// All four light up and burst (unlocked / saved).
  void success(SkyController sky) {
    for (final s in _stars) {
      sky.burst(sky.at(s.x, s.y), 30, speed: 5);
    }
    HapticFeedback.mediumImpact();
  }

  /// The stars fall and the PIN clears (wrong PIN / didn't match).
  void fail() {
    for (final s in _stars) {
      s
        ..fall = true
        ..vy = -3;
    }
    pin = '';
    HapticFeedback.heavyImpact();
  }

  void clear() {
    pin = '';
    for (final s in _stars) {
      if (!s.fall) s.k = 0;
    }
  }

  void paint(Canvas canvas, Size size, SkyController sky) {
    final dt = sky.dt, t = sky.t, u = sky.s;
    final line = Paint()
      ..color = Sky.soft.withValues(alpha: .7)
      ..strokeWidth = 1.4;
    for (var i = 1; i < length; i++) {
      final a = _stars[i - 1], b = _stars[i];
      if (a.k > .5 && b.k > .5 && !a.fall) canvas.drawLine(sky.at(a.x, a.y), sky.at(b.x, b.y), line);
    }
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..color = Sky.mint.withValues(alpha: .4);
    for (var i = 0; i < length; i++) {
      final s = _stars[i];
      if (s.fall) {
        s.vy += .5 * dt;
        s.y += s.vy * dt;
        if (s.y > Sky.designHeight + 30) {
          s
            ..fall = false
            ..y = s.y0
            ..k = 0;
        }
      }
      canvas.drawCircle(sky.at(s.x, s.y0), 12 * u, ring);
      final p = sky.at(s.x, s.y);
      final r = 1 + s.k * 3 + (s.k > 0 ? math.sin(t * 4 + i) * .4 : 0);
      drawStar(canvas, p.dx, p.dy, r, .25 + s.k * .75, day: sky.day);
    }
  }
}

/// Round 66px keys, 1 to 9, 0 and ⌫, from the App lock design.
class SkyKeypad extends StatelessWidget {
  const SkyKeypad({super.key, required this.onKey, this.enabled = true});

  final ValueChanged<String> onKey;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    Widget key(String l) {
      if (l.isEmpty) return const SizedBox(width: 66, height: 66);
      final del = l == '⌫';
      return Semantics(
        button: true,
        label: del ? 'Delete' : l,
        excludeSemantics: true,
        child: Material(
          color: tokens.day ? const Color.fromRGBO(255, 255, 255, .6) : const Color.fromRGBO(13, 22, 30, .5),
          shape: CircleBorder(side: BorderSide(color: del ? Colors.transparent : Sky.mint.withValues(alpha: .25))),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: enabled ? () => onKey(l) : null,
            child: SizedBox(
              width: 66,
              height: 66,
              child: Center(child: Text(l, style: Sky.body2(size: 26, weight: FontWeight.w500, color: tokens.fg))),
            ),
          ),
        ),
      );
    }

    const rows = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['', '0', '⌫'],
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var r = 0; r < rows.length; r++) ...[
          if (r > 0) const SizedBox(height: 14),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var c = 0; c < 3; c++) ...[
                if (c > 0) const SizedBox(width: 30),
                key(rows[r][c]),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

/// The shared App lock layout: kicker, heading, a message that shakes on
/// error, and the keypad, over a sky painted with [PinStars].
class PinLockLayout extends StatelessWidget {
  const PinLockLayout({
    super.key,
    required this.kicker,
    required this.headingBefore,
    required this.headingAccent,
    required this.message,
    required this.onKey,
    this.error = false,
    this.shake = 0,
    this.keypadEnabled = true,
    this.footer,
    this.leading,
  });

  final String kicker;
  final String headingBefore;
  final String headingAccent;
  final String message;
  final bool error;
  final int shake;
  final ValueChanged<String> onKey;
  final bool keypadEnabled;
  final Widget? footer;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    final h = MediaQuery.sizeOf(context).height;
    final top = MediaQuery.paddingOf(context).top;
    return Stack(
      children: [
        if (leading != null) Positioned(left: 22, top: 22, child: leading!),
        Positioned(
          left: 22,
          right: 22,
          top: h * 90 / Sky.designHeight - top,
          child: Column(
            children: [
              Text(kicker, textAlign: TextAlign.center, style: Sky.label(color: tokens.muted).copyWith(letterSpacing: 12 * .16)),
              const SizedBox(height: 8),
              SkyHeading(before: headingBefore, accent: headingAccent, size: 36, align: TextAlign.center),
              const SizedBox(height: 8),
              Shake(
                trigger: shake,
                child: Text(
                  message,
                  key: ValueKey(message),
                  textAlign: TextAlign.center,
                  style: Sky.body2(size: 14, color: error ? Sky.error : tokens.muted),
                ),
              ),
            ],
          ),
        ),
        Positioned(
          left: 22,
          right: 22,
          top: h * 420 / Sky.designHeight - top,
          bottom: footer == null ? 16 : 70,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.topCenter,
            child: SkyKeypad(onKey: onKey, enabled: keypadEnabled),
          ),
        ),
        if (footer != null) Positioned(left: 22, right: 22, bottom: 16, child: Center(child: footer)),
      ],
    );
  }
}
