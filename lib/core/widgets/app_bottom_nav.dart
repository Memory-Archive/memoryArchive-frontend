import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../routing/app_routes.dart';
import '../sky/sky_theme.dart';

enum AppTab { home, timeline, places, profile }

/// The floating pill from the designs: Sky · Timeline · (+) · Places ·
/// Profile. The current tab sits in a soft mint circle; the + glows.
class AppBottomNav extends StatelessWidget {
  const AppBottomNav({super.key, required this.current});

  final AppTab current;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 22),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Container(
          height: 62,
          decoration: BoxDecoration(
            color: tokens.nav,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: tokens.navBorder),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _Item(tab: AppTab.home, current: current, label: 'Sky', icon: SkyIcon.sky, route: AppRoutes.home),
              _Item(
                tab: AppTab.timeline,
                current: current,
                label: 'Timeline',
                icon: SkyIcon.timeline,
                route: AppRoutes.timeline,
              ),
              const _Create(),
              _Item(tab: AppTab.places, current: current, label: 'Places', icon: SkyIcon.pin, route: AppRoutes.places),
              _Item(
                tab: AppTab.profile,
                current: current,
                label: 'Profile',
                icon: SkyIcon.person,
                route: AppRoutes.profile,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({required this.tab, required this.current, required this.label, required this.icon, required this.route});

  final AppTab tab;
  final AppTab current;
  final String label;
  final SkyIcon icon;
  final String route;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    final selected = tab == current;
    final color = selected ? (tokens.day ? Sky.dayAccent : Sky.mint) : tokens.muted;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        child: InkResponse(
          onTap: selected ? null : () => context.go(route),
          radius: 26,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: selected ? (tokens.day ? const Color(0x406EF0C2) : const Color(0x296EF0C2)) : Colors.transparent,
            ),
            alignment: Alignment.center,
            child: SkyIconView(icon, color: color),
          ),
        ),
      ),
    );
  }
}

class _Create extends StatelessWidget {
  const _Create();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'New memory',
      excludeSemantics: true,
      child: Tooltip(
        message: 'New memory',
        child: GestureDetector(
          onTap: () => context.push(AppRoutes.createMemory),
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: Container(
              width: 52,
              height: 52,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Sky.mint,
                boxShadow: [BoxShadow(color: Color(0x992FE0A0), blurRadius: 24)],
              ),
              alignment: Alignment.center,
              child: const SkyIconView(SkyIcon.plus, color: Sky.onMint, size: 24, stroke: 2.6),
            ),
          ),
        ),
      ),
    );
  }
}

enum SkyIcon { sky, timeline, plus, pin, person, search, locate }

/// The nav icons, drawn from the design's 24 × 24 SVG paths.
class SkyIconView extends StatelessWidget {
  const SkyIconView(this.icon, {super.key, required this.color, this.size = 22, this.stroke = 2});

  final SkyIcon icon;
  final Color color;
  final double size;
  final double stroke;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _IconPainter(icon, color, stroke));
}

class _IconPainter extends CustomPainter {
  _IconPainter(this.icon, this.color, this.stroke);

  final SkyIcon icon;
  final Color color;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    switch (icon) {
      case SkyIcon.sky:
        canvas.drawPath(
          Path()
            ..moveTo(12, 3)
            ..lineTo(14, 8)
            ..lineTo(19, 10)
            ..lineTo(14, 12)
            ..lineTo(12, 17)
            ..lineTo(10, 12)
            ..lineTo(5, 10)
            ..lineTo(10, 8)
            ..close(),
          p,
        );
      case SkyIcon.timeline:
        canvas
          ..drawLine(const Offset(4, 6), const Offset(20, 6), p)
          ..drawLine(const Offset(4, 12), const Offset(14, 12), p)
          ..drawLine(const Offset(4, 18), const Offset(17, 18), p);
      case SkyIcon.plus:
        canvas
          ..drawLine(const Offset(12, 5), const Offset(12, 19), p)
          ..drawLine(const Offset(5, 12), const Offset(19, 12), p);
      case SkyIcon.pin:
        final path = Path()
          ..moveTo(12, 21)
          ..cubicTo(12, 21, 5, 14.5, 5, 9)
          ..arcToPoint(const Offset(19, 9), radius: const Radius.circular(7))
          ..cubicTo(19, 14.5, 12, 21, 12, 21)
          ..close();
        canvas
          ..drawPath(path, p)
          ..drawCircle(const Offset(12, 9), 2.5, p);
      case SkyIcon.person:
        canvas
          ..drawCircle(const Offset(12, 8), 4, p)
          ..drawArc(const Rect.fromLTWH(4, 13, 16, 16), 3.1416, 3.1416, false, p);
      case SkyIcon.search:
        canvas
          ..drawCircle(const Offset(11, 11), 6, p)
          ..drawLine(const Offset(15.5, 15.5), const Offset(20, 20), p);
      case SkyIcon.locate:
        canvas
          ..drawCircle(const Offset(12, 12), 6.5, p)
          ..drawCircle(const Offset(12, 12), 1.6, p..style = PaintingStyle.fill)
          ..drawLine(const Offset(12, 2), const Offset(12, 5.5), p..style = PaintingStyle.stroke)
          ..drawLine(const Offset(12, 18.5), const Offset(12, 22), p)
          ..drawLine(const Offset(2, 12), const Offset(5.5, 12), p)
          ..drawLine(const Offset(18.5, 12), const Offset(22, 12), p);
    }
  }

  @override
  bool shouldRepaint(_IconPainter old) => old.color != color || old.icon != icon;
}
