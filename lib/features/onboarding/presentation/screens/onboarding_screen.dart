import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/session/session_manager.dart';
import '../../../../core/sky/ghost_finger.dart';
import '../../../../core/sky/sky_page.dart';
import '../../../../core/sky/sky_scene.dart';
import '../../../../core/sky/sky_theme.dart';
import '../../../../core/sky/sky_widgets.dart';

/// Opened from the splash's "Begin": three steps the user can play with.
/// 1. Tap to light stars.
/// 2. Drag through five stars to draw a place's constellation.
/// 3. Spin a whole galaxy.
///
/// Playing is optional: swipe left (or tap Next) for the next step and swipe
/// right to go back. On the galaxy step a sideways drag on the galaxy spins
/// it, so going back there is a swipe on the text below it.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _Pt {
  _Pt(this.x, this.y);

  final double x;
  final double y;
  bool on = false;
}

class _Arm {
  _Arm(this.r, this.a, this.s);

  final double r;
  final double a;
  final double s;
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _sky = SkyController();
  int _step = 0;
  bool _ready = false;

  // Step 1.
  final List<Offset> _placed = [];

  // Step 2, in the 390 × 844 design frame.
  final List<_Pt> _shape = [for (final p in const [[110.0, 300.0], [170.0, 250.0], [235.0, 290.0], [290.0, 230.0], [250.0, 360.0]]) _Pt(p[0], p[1])];
  final List<_Pt> _chain = [];
  bool _drawing = false;

  // Step 3.
  final List<_Arm> _galaxy = [];
  double _rot = 0;
  double _vr = .004;
  double? _lastX;
  double _fade = 1;

  // Swipe between steps.
  Offset? _start;
  DateTime _startTime = DateTime.now();
  bool _linkedThisGesture = false;

  static const _copy = [
    ['STEP 1 · STARS', 'Every memory is a star.', 'A photo, a note, a day you never want to lose. Each one glows in your sky.'],
    ['STEP 2 · PLACES', 'Places pull them together.', 'Memories from the same place link into a constellation you can visit any time.'],
    ['STEP 3 · YOUR SKY', 'Your whole life, as a sky.', 'Spin it, fly through it, and watch it grow with every trip and every ordinary Tuesday.'],
  ];

  @override
  void initState() {
    super.initState();
    for (var i = 0; i < 520; i++) {
      final arm = i % 3;
      final r = 8 + math.pow(_sky.rnd(), .7).toDouble() * 150;
      _galaxy.add(_Arm(r, arm * 2.094 + r * .035 + (_sky.rnd() - .5) * .5, .4 + _sky.rnd() * .9));
    }
    _setHints();
  }

  @override
  void dispose() {
    _sky.dispose();
    super.dispose();
  }

  void _setHints() {
    final hints = switch (_step) {
      0 => [
          GhostHint(GhostKind.tap, [() => _sky.at(120, 300)], label: 'tap'),
          GhostHint(GhostKind.tap, [() => _sky.at(260, 380)], label: 'tap'),
          GhostHint(GhostKind.tap, [() => _sky.at(170, 480)], label: 'tap'),
          GhostHint(GhostKind.drag, [() => _sky.at(320, 640), () => _sky.at(90, 640)], label: 'swipe'),
        ],
      1 => [
          GhostHint(GhostKind.drag, [for (final q in _shape) () => _sky.at(q.x, q.y)], label: 'connect'),
          GhostHint(GhostKind.drag, [() => _sky.at(320, 640), () => _sky.at(90, 640)], label: 'swipe'),
        ],
      _ => [GhostHint(GhostKind.drag, [() => _sky.at(90, 330), () => _sky.at(300, 330)], label: 'spin')],
    };
    _sky.hints(hints, max: 6);
  }

  Future<void> _finish(String route) async {
    await getIt<SessionManager>().markOnboardingSeen();
    if (!mounted) return;
    context.go(route);
  }

  void _next() => _goTo(_step + 1);

  /// Moves to step [step] (0–2). Whatever the user played with on a step is
  /// kept, so going back shows it again.
  void _goTo(int step) {
    if (step < 0 || step > 2 || step == _step) return;
    setState(() {
      _step = step;
      _ready = switch (step) {
        0 => _placed.length >= 3,
        1 => _chain.length == _shape.length,
        _ => false,
      };
      _fade = 0;
    });
    _setHints();
    if (_step == 1 && _chain.length < _shape.length) {
      for (var i = 0; i < _shape.length; i++) {
        Future<void>.delayed(Duration(milliseconds: i * 120), () {
          if (mounted) _sky.burst(_sky.at(_shape[i].x, _shape[i].y), 10, speed: 2);
        });
      }
    }
  }

  _Pt? _hit(Offset p, double radius, {bool onlyOff = false}) {
    for (final q in _shape) {
      if (onlyOff && q.on) continue;
      if ((_sky.at(q.x, q.y) - p).distance < radius) return q;
    }
    return null;
  }

  void _link(_Pt q) {
    _linkedThisGesture = true;
    q.on = true;
    _chain.add(q);
    _sky.burst(_sky.at(q.x, q.y), 14, speed: 3);
    if (_chain.length == _shape.length) {
      for (final s in _shape) {
        _sky.burst(_sky.at(s.x, s.y), 22, speed: 4);
      }
      _ready = true;
      _sky.ghost?.retire();
      _drawing = false;
    }
    setState(() {});
  }

  void _down(PointerDownEvent e) {
    final p = e.position; // The scene fills the screen, so global = scene coordinates.
    _start = p;
    _startTime = DateTime.now();
    _linkedThisGesture = false;
    if (_step == 1) {
      _drawing = true;
      final h = _hit(p, 30);
      if (h != null && !h.on) _link(h);
    }
    if (_step == 2) _lastX = p.dx;
  }

  void _move(PointerMoveEvent e) {
    final p = e.position; // The scene fills the screen, so global = scene coordinates.
    if (_step == 1 && _drawing) {
      final h = _hit(p, 26, onlyOff: true);
      if (h != null) _link(h);
    }
    if (_step == 2 && _lastX != null) {
      _vr = (p.dx - _lastX!) * .004;
      _lastX = p.dx;
    }
  }

  void _up(PointerUpEvent e) {
    final start = _start;
    _start = null;
    if (start != null) {
      final d = e.position - start;
      final quick = DateTime.now().difference(_startTime) < const Duration(milliseconds: 700);
      final swipe = quick && d.dx.abs() > 70 && d.dy.abs() < d.dx.abs() * .6 && !_linkedThisGesture;
      if (swipe) {
        if (d.dx < 0) {
          _next();
        } else if (_step < 2 || start.dy > _sky.ay(500)) {
          // On the galaxy, a drag across it spins it; only a swipe on the
          // text below goes back.
          _goTo(_step - 1);
        }
      } else if (_step == 0 && d.distance < 14) {
        _lightStar(e.position);
      }
    }
    _cancel(e);
  }

  /// Step 1: a tap lights a star (up to three), like the design.
  void _lightStar(Offset p) {
    if (_placed.length >= 3 || p.dy >= _sky.ay(560)) return;
    _placed.add(p);
    _sky.burst(p, 26, speed: 4);
    setState(() => _ready = _placed.length >= 3);
    if (_ready) _sky.ghost?.retire();
  }

  void _cancel(PointerEvent _) {
    _drawing = false;
    _lastX = null;
    if (_step == 1 && _chain.length < _shape.length) {
      for (final q in _chain) {
        q.on = false;
      }
      _chain.clear();
      setState(() {});
    }
  }

  void _paint(Canvas canvas, Size size, SkyController sky) {
    final t = sky.t;
    final dt = sky.dt;
    final accent = sky.day > .5 ? Sky.dayStar : Sky.mint;
    _fade = math.min(1, _fade + .03 * dt);
    if (_step == 0) {
      final center = sky.at(Sky.designWidth / 2, 330);
      if (_placed.isEmpty) {
        final a = .3 + .3 * math.sin(t * 3);
        final paint = Paint()
          ..style = PaintingStyle.stroke
          ..color = accent.withValues(alpha: a.clamp(0.0, 1.0));
        _dashedCircle(canvas, center, 40 + 6 * math.sin(t * 3), paint, 4, 6);
        drawSkyText(canvas, 'tap', center + const Offset(0, 5), Sky.body2(size: 14, weight: FontWeight.w600, color: Sky.softer),
            alpha: a + .2);
      }
      for (var i = 0; i < _placed.length; i++) {
        drawStar(canvas, _placed[i].dx, _placed[i].dy, 3.2 + math.sin(t * 2 + i) * .4, 1, day: sky.day);
      }
      if (_placed.length > 1) {
        final paint = Paint()
          ..style = PaintingStyle.stroke
          ..color = accent.withValues(alpha: .25);
        for (var i = 1; i < _placed.length; i++) {
          _dashedLine(canvas, _placed[i - 1], _placed[i], paint, 2, 6);
        }
      }
    } else if (_step == 1) {
      final line = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..color = (sky.day > .5 ? Sky.dayStar : Sky.soft).withValues(alpha: _fade);
      if (_chain.isNotEmpty) {
        final path = Path();
        for (var i = 0; i < _chain.length; i++) {
          final p = sky.at(_chain[i].x, _chain[i].y);
          i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
        }
        if (_drawing && sky.pointerDown && sky.pointer != null) path.lineTo(sky.pointer!.dx, sky.pointer!.dy);
        canvas.drawPath(path, line);
      }
      for (var i = 0; i < _shape.length; i++) {
        final q = _shape[i];
        final p = sky.at(q.x, q.y);
        drawStar(canvas, p.dx, p.dy, q.on ? 4 : 2 + math.sin(t * 3 + i) * .6, _fade * (q.on ? 1 : .6), day: sky.day);
      }
      if (_chain.length == _shape.length) {
        drawSkyText(canvas, 'Dahab', sky.at(200, 430), Sky.heading(size: 34, color: sky.day > .5 ? Sky.dayText : Sky.text),
            alpha: .4 + .2 * math.sin(t * 2));
      } else if (_chain.isEmpty) {
        final k = (t * .6) % 1;
        final a = sky.at(_shape[0].x, _shape[0].y);
        final b = sky.at(_shape[1].x, _shape[1].y);
        final p = Offset.lerp(a, b, k)!;
        drawStar(canvas, p.dx, p.dy, 1.4, .8 * _fade, day: sky.day);
      }
    } else {
      _rot += _vr * dt;
      _vr += (.004 - _vr) * .01 * dt;
      final c = sky.at(Sky.designWidth / 2, 320);
      final scale = sky.s;
      canvas.drawCircle(
        c,
        90 * scale,
        Paint()
          ..shader = ui.Gradient.radial(c, 90 * scale, [
            Color.fromRGBO(159, 242, 207, .35 * _fade),
            const Color.fromRGBO(159, 242, 207, 0),
          ]),
      );
      for (final g in _galaxy) {
        final a = g.a + _rot * (1.6 - g.r / 150);
        drawStar(canvas, c.dx + math.cos(a) * g.r * scale, c.dy + math.sin(a) * g.r * .55 * scale, g.s, _fade * (.35 + g.s * .5),
            day: sky.day);
      }
    }
  }

  static void _dashedCircle(Canvas canvas, Offset c, double r, Paint paint, double dash, double gap) {
    final circumference = 2 * math.pi * r;
    final n = (circumference / (dash + gap)).floor();
    for (var i = 0; i < n; i++) {
      final start = i * (dash + gap) / r;
      canvas.drawArc(Rect.fromCircle(center: c, radius: r), start, dash / r, false, paint);
    }
  }

  static void _dashedLine(Canvas canvas, Offset a, Offset b, Paint paint, double dash, double gap) {
    final length = (b - a).distance;
    if (length == 0) return;
    final dir = (b - a) / length;
    for (var d = 0.0; d < length; d += dash + gap) {
      canvas.drawLine(a + dir * d, a + dir * math.min(length, d + dash), paint);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    final copy = _copy[_step];
    final task = switch (_step) {
      0 => _ready ? '✦ ✦ ✦' : '✦ ${_placed.length} / 3',
      1 => _ready ? '✦ Dahab' : '◉ ${_chain.length} / 5',
      _ => '',
    };
    return SkyPage(
      controller: _sky,
      layers: [_paint],
      child: LayoutBuilder(
        builder: (context, box) => Stack(
          children: [
            Positioned.fill(
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: _down,
                onPointerMove: _move,
                onPointerUp: _up,
                onPointerCancel: (e) {
                  _start = null;
                  _cancel(e);
                },
              ),
            ),
            Positioned(
              left: 24,
              right: 24,
              top: 18,
              child: Row(
                children: [
                  for (var i = 0; i < 3; i++) ...[
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      width: 26,
                      height: 4,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(4),
                        color: i <= _step ? tokens.accent : tokens.fg.withValues(alpha: .18),
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  const Spacer(),
                  SkyLink(label: 'Skip', weight: FontWeight.w700, onTap: () => _finish(AppRoutes.register)),
                ],
              ),
            ),
            if (task.isNotEmpty)
              Positioned(
                left: 0,
                right: 0,
                top: 96 * box.maxHeight / Sky.designHeight,
                child: IgnorePointer(
                  child: Center(
                    child: Container(
                      height: 32,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: tokens.accent.withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: tokens.accent.withValues(alpha: .35)),
                      ),
                      alignment: Alignment.center,
                      child: Text(task,
                          style: Sky.body2(size: 14, weight: FontWeight.w700, color: tokens.day ? tokens.accent : Sky.softer)),
                    ),
                  ),
                ),
              ),
            Positioned(
              left: 24,
              right: 24,
              bottom: 128,
              child: IgnorePointer(
                child: Rise(
                  key: ValueKey(_step),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkyKicker(copy[0]),
                      const SizedBox(height: 10),
                      Text(copy[1], style: Sky.heading(size: 44, color: tokens.fg)),
                      const SizedBox(height: 12),
                      Text(copy[2], style: Sky.body2(size: 15, color: tokens.body, height: 1.5)),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 24,
              right: 24,
              bottom: 32,
              child: _step == 2
                  ? Row(
                      children: [
                        Expanded(
                          flex: 10,
                          child: GhostButton(label: 'Log in', height: 54, expand: true, onPressed: () => _finish(AppRoutes.login)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 14,
                          child: SkyButton(label: 'Create my sky', onPressed: () => _finish(AppRoutes.register)),
                        ),
                      ],
                    )
                  : SkyButton(label: 'Next', onPressed: _next),
            ),
          ],
        ),
      ),
    );
  }
}
