import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import 'sky_scene.dart';
import 'sky_theme.dart';

enum GhostKind { tap, hold, drag, flick }

/// One hint: a see-through finger that shows a gesture after a quiet moment.
class GhostHint {
  const GhostHint(this.kind, this.points, {this.label, this.when});

  final GhostKind kind;

  /// Where the finger goes. Each point is read every frame, so it can follow
  /// something that moves.
  final List<Offset? Function()> points;
  final String? label;

  /// Only shown while this is true.
  final bool Function()? when;
}

/// The design's "ghost finger" (`mkGhost`): after 6.5 s without a touch it
/// shows the next gesture to try, then hides once the user has touched the
/// screen [max] times.
class GhostFinger {
  GhostFinger({List<GhostHint> hints = const [], this.max = 4}) : _hints = hints {
    _t0 = _now();
    _idle = _now() - 4600;
  }

  List<GhostHint> _hints;
  int max;
  late double _t0;
  late double _idle;
  int _n = 0;
  bool _done = false;

  static double _now() => DateTime.now().microsecondsSinceEpoch / 1000;

  void set(List<GhostHint> hints, {int? max}) {
    _hints = hints;
    _t0 = _now();
    _idle = _now() - 4600;
    _n = 0;
    _done = false;
    if (max != null) this.max = max;
  }

  void touch() {
    _idle = _now();
    _n++;
    if (_n >= max) _done = true;
  }

  void retire() => _done = true;

  void show() {
    _done = false;
    _idle = -1e12;
    _t0 = _now();
  }

  static double _ez(double t) => t < .5 ? 2 * t * t : 1 - math.pow(-2 * t + 2, 2).toDouble() / 2;
  static double _cl(double v) => v.clamp(0.0, 1.0);

  static Offset _at(List<Offset> p, double k) {
    if (p.length == 1) return p.first;
    final sg = (p.length - 1) * k;
    final i = math.min(p.length - 2, sg.floor());
    final f = sg - i;
    return Offset(p[i].dx + (p[i + 1].dx - p[i].dx) * f, p[i].dy + (p[i + 1].dy - p[i].dy) * f);
  }

  void paint(Canvas canvas, Size size, {double day = 0}) {
    final now = _now();
    if (_done || _hints.isEmpty || now - _idle < 6500) return;
    final list = _hints.where((h) => h.when == null || h.when!()).toList();
    if (list.isEmpty) return;
    const cycle = 3400.0;
    final el = now - math.max(_t0, _idle + 6500);
    final hint = list[(el / cycle).floor() % list.length];
    final k = (el % cycle) / 2700;
    if (k > 1) return;
    final pts = <Offset>[];
    for (final f in hint.points) {
      final p = f();
      if (p == null || p.dx.isNaN) return;
      pts.add(p);
    }
    final fade = math.min(1.0, math.min(k * 7, (1 - k) * 7));
    double x;
    double y;
    var press = 0.0;
    var ring = -1.0;
    var rip = -1.0;
    var s = 0.0;
    switch (hint.kind) {
      case GhostKind.tap:
        final a = _ez(_cl(k / .45));
        x = pts[0].dx + (1 - a) * 34;
        y = pts[0].dy + (1 - a) * 46;
        press = k > .45 && k < .6 ? 1 : 0;
        if (k > .45) rip = (k - .45) / .55;
      case GhostKind.hold:
        final a = _ez(_cl(k / .2));
        x = pts[0].dx + (1 - a) * 34;
        y = pts[0].dy + (1 - a) * 46;
        press = k > .2 && k < .9 ? 1 : 0;
        ring = _cl((k - .22) / .6);
      case GhostKind.drag:
      case GhostKind.flick:
        final flick = hint.kind == GhostKind.flick;
        s = flick ? math.pow(_cl((k - .35) / .2), 2).toDouble() : _ez(_cl((k - .2) / .6));
        final p = _at(pts, s);
        x = p.dx;
        y = p.dy;
        press = k > .15 && k < (flick ? .58 : .84) ? 1 : 0;
    }
    final paint = Paint();
    const trail = Sky.softer;
    if (hint.kind == GhostKind.drag || hint.kind == GhostKind.flick) {
      for (var j = 1; j < 14; j++) {
        final q = _at(pts, math.max(0, s - j * .035));
        paint.color = trail.withValues(alpha: _cl(fade * press * (1 - j / 14) * .55));
        canvas.drawCircle(q, 3.2 - j * .18, paint);
      }
    }
    final stroke = Paint()..style = PaintingStyle.stroke;
    final c = Offset(x, y);
    if (rip >= 0) {
      stroke
        ..color = trail.withValues(alpha: _cl(fade * (1 - rip)))
        ..strokeWidth = 2;
      canvas.drawCircle(c, 14 + rip * 34, stroke);
    }
    final r = press > 0 ? 13.0 : 17.0;
    paint
      ..color = const Color(0xFFFFFFFF).withValues(alpha: fade)
      ..shader = ui.Gradient.radial(c, r * 2.4, const [
        Color.fromRGBO(255, 255, 255, .55),
        Color.fromRGBO(185, 255, 228, .22),
        Color.fromRGBO(185, 255, 228, 0),
      ], const [
        0,
        .45,
        1,
      ]);
    canvas.saveLayer(Rect.fromCircle(center: c, radius: r * 2.6), Paint()..color = Color.fromRGBO(0, 0, 0, fade));
    canvas.drawCircle(c, r * 2.4, paint);
    paint.shader = null;
    stroke
      ..color = const Color.fromRGBO(255, 255, 255, .9)
      ..strokeWidth = 2;
    canvas.drawCircle(c, r, stroke);
    paint.color = const Color(0xFFFFFFFF);
    canvas.drawCircle(c, 3, paint);
    if (ring >= 0) {
      stroke
        ..color = Sky.mint
        ..strokeWidth = 3;
      canvas.drawArc(Rect.fromCircle(center: c, radius: 26), -1.57, ring * 6.28, false, stroke);
    }
    canvas.restore();

    final label = hint.label;
    if (label != null) {
      final text = label.toUpperCase();
      final tp = TextPainter(
        text: TextSpan(text: text, style: Sky.body2(size: 11, weight: FontWeight.w700, color: trail)),
        textDirection: TextDirection.ltr,
      )..layout();
      final tw = tp.width + 16;
      final lx = math.min(x + 24, size.width - tw - 6);
      final ly = y - 34;
      final rect = RRect.fromRectAndRadius(Rect.fromLTWH(lx, ly, tw, 22), const Radius.circular(11));
      canvas.saveLayer(rect.outerRect.inflate(2), Paint()..color = Color.fromRGBO(0, 0, 0, fade * .95));
      canvas.drawRRect(rect, Paint()..color = const Color.fromRGBO(6, 9, 20, .75));
      canvas.drawRRect(
        rect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = const Color.fromRGBO(110, 240, 194, .5),
      );
      tp.paint(canvas, Offset(lx + 8, ly + (22 - tp.height) / 2));
      canvas.restore();
      tp.dispose();
    }
  }
}

/// Puts a ghost finger on a scene's controller.
extension SkyGhost on SkyController {
  GhostFinger hints(List<GhostHint> list, {int max = 4}) {
    final g = ghost ??= GhostFinger(max: max);
    g.set(list, max: max);
    return g;
  }
}
