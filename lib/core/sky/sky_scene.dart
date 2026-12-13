import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'ghost_finger.dart';
import 'sky_theme.dart';

/// Paints one layer of a scene, on top of the star field.
typedef SkyPaint = void Function(Canvas canvas, Size size, SkyController sky);

/// A spark from [SkyController.burst].
class SkyParticle {
  SkyParticle(this.x, this.y, this.vx, this.vy, {this.g = 0, this.color});

  double x;
  double y;
  double vx;
  double vy;
  double life = 1;
  final double g;
  final Color? color;
}

class SkyRipple {
  SkyRipple(this.x, this.y);

  final double x;
  final double y;
  double r = 3;
  double life = 1;
}

class _BgStar {
  _BgStar(this.x, this.y, this.z, this.ph, this.r);

  double x;
  double y;
  final double z;
  final double ph;
  final double r;
  double vy = 0;
}

/// State shared by a [SkyScene] and the screen that owns it: the pointer,
/// sparks, ripples, the warp and fall effects and the day/night blend.
///
/// It is a port of the `SCENE` block that every screen in the design repo
/// shares, so the screens feel the same as the prototype.
class SkyController extends ChangeNotifier {
  SkyController({int seed = 13}) : _seed = seed;

  int _seed;

  /// The design's seeded random numbers (`seed * 16807 % 2147483647`), so
  /// every screen draws the same sky as the prototype.
  double rnd() {
    _seed = (_seed * 16807) % 2147483647;
    return _seed / 2147483647;
  }

  Size size = Size.zero;

  /// Seconds since the scene started, and the last frame step (1 = 16.7 ms).
  double t = 0;
  double dt = 1;

  Offset? pointer;
  bool pointerDown = false;

  double warp = 0;
  double day = 0;
  double dayTarget = 0;
  bool fall = false;

  final List<SkyParticle> particles = [];
  final List<SkyRipple> ripples = [];
  final List<_BgStar> _stars = [];

  GhostFinger? ghost;

  /// Width scale against the 390 px design frame.
  double get s => size.width == 0 ? 1 : size.width / Sky.designWidth;

  /// A point of the 390 × 844 design frame on this screen.
  Offset at(double x, double y) => Offset(x * size.width / Sky.designWidth, y * size.height / Sky.designHeight);

  double ax(double x) => x * size.width / Sky.designWidth;
  double ay(double y) => y * size.height / Sky.designHeight;

  /// Sparks flying out of [p] and a ripple, like `burst()` in the design.
  void burst(Offset p, int n, {double speed = 3, double gravity = 0, Color? color, bool ripple = true}) {
    for (var i = 0; i < n; i++) {
      final a = rnd() * 6.28;
      final v = (.4 + rnd()) * speed;
      particles.add(SkyParticle(p.dx, p.dy, math.cos(a) * v, math.sin(a) * v, g: gravity, color: color));
    }
    if (ripple) ripples.add(SkyRipple(p.dx, p.dy));
  }

  void addRipple(Offset p) => ripples.add(SkyRipple(p.dx, p.dy));

  /// Stars stream outward (log in, unlock, splash). Runs about 1.5 s.
  Future<void> playWarp() async {
    for (var k = 1; k <= 90; k++) {
      warp = math.min(1.4, k / 40);
      await Future<void>.delayed(const Duration(milliseconds: 16));
      if (_disposed) return;
    }
    warp = 0;
  }

  /// Every background star falls (wrong password, log out).
  void startFall() => fall = true;

  void stopFall() {
    fall = false;
    _stars.clear();
  }

  bool _disposed = false;

  void _ensureStars(Size s) {
    if (_stars.isNotEmpty && s == size) return;
    final old = size;
    size = s;
    if (_stars.isNotEmpty && old.width > 0 && old.height > 0) {
      for (final star in _stars) {
        star.x *= s.width / old.width;
        star.y *= s.height / old.height;
      }
      return;
    }
    _stars.clear();
    var seed = 13;
    double r() {
      seed = (seed * 16807) % 2147483647;
      return seed / 2147483647;
    }

    for (var i = 0; i < 210; i++) {
      _stars.add(_BgStar(r() * s.width, r() * s.height, const [.3, .6, 1.0][i % 3], r() * 6.3, .6 + r() * .9));
    }
  }

  void _tick(double dt, double t) {
    this.dt = dt;
    this.t = t;
    day += (dayTarget - day) * .06;
    for (var i = particles.length - 1; i >= 0; i--) {
      final p = particles[i];
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.vx *= .95;
      p.vy *= .95;
      p.vy += p.g * dt;
      p.life -= .02 * dt;
      if (p.life <= 0) particles.removeAt(i);
    }
    for (var i = ripples.length - 1; i >= 0; i--) {
      final r = ripples[i];
      r.r += 2.6 * dt;
      r.life -= .022 * dt;
      if (r.life <= 0) ripples.removeAt(i);
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// The glow used for every star (a 64 px radial gradient).
abstract final class StarSprite {
  static ui.Image? _night;
  static ui.Image? _gold;
  static ui.Image? _day;

  static ui.Image _make(List<Color> colors) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final paint = Paint()
      ..shader = ui.Gradient.radial(const Offset(32, 32), 32, colors, const [0, .18, .45, 1]);
    canvas.drawRect(const Rect.fromLTWH(0, 0, 64, 64), paint);
    return recorder.endRecording().toImageSync(64, 64);
  }

  static ui.Image get night => _night ??= _make(const [
        Color.fromRGBO(230, 255, 246, 1),
        Color.fromRGBO(110, 240, 194, .9),
        Color.fromRGBO(47, 181, 136, .25),
        Color.fromRGBO(47, 181, 136, 0),
      ]);

  static ui.Image get gold => _gold ??= _make(const [
        Color.fromRGBO(255, 249, 230, 1),
        Color.fromRGBO(255, 211, 110, .9),
        Color.fromRGBO(255, 180, 70, .25),
        Color.fromRGBO(255, 180, 70, 0),
      ]);

  static ui.Image get daylight => _day ??= _make(const [
        Color.fromRGBO(255, 255, 255, 1),
        Color.fromRGBO(31, 165, 122, .85),
        Color.fromRGBO(31, 165, 122, .22),
        Color.fromRGBO(31, 165, 122, 0),
      ]);
}

final Paint _spritePaint = Paint()..filterQuality = FilterQuality.low;

/// Draws one glowing star of radius [r] (the glow is 7 × r), like `star()`.
void drawStar(Canvas canvas, double x, double y, double r, double a, {ui.Image? sprite, double day = 0}) {
  final alpha = a.clamp(0.0, 1.0);
  if (alpha <= 0 || r <= 0) return;
  final img = sprite ?? (day > .5 ? StarSprite.daylight : StarSprite.night);
  final size = r * 7;
  _spritePaint.color = Color.fromRGBO(255, 255, 255, alpha);
  canvas.drawImageRect(img, const Rect.fromLTWH(0, 0, 64, 64), Rect.fromLTWH(x - size, y - size, size * 2, size * 2), _spritePaint);
}

/// Text on the canvas. [align] places [at] at the left, centre or right.
void drawSkyText(
  Canvas canvas,
  String text,
  Offset at,
  TextStyle style, {
  TextAlign align = TextAlign.center,
  double alpha = 1,
  double? maxWidth,
}) {
  if (alpha <= 0 || text.isEmpty) return;
  final color = (style.color ?? Sky.text);
  final painter = TextPainter(
    text: TextSpan(text: text, style: style.copyWith(color: color.withValues(alpha: color.a * alpha.clamp(0.0, 1.0)))),
    textAlign: align,
    textDirection: TextDirection.ltr,
    maxLines: maxWidth == null ? 1 : 2,
    ellipsis: maxWidth == null ? null : '…',
  )..layout(maxWidth: maxWidth ?? double.infinity);
  final dx = switch (align) {
    TextAlign.center => at.dx - painter.width / 2,
    TextAlign.right || TextAlign.end => at.dx - painter.width,
    _ => at.dx,
  };
  // [at] is the text's baseline, like canvas fillText.
  final baseline = painter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
  painter.paint(canvas, Offset(dx, at.dy - baseline));
  painter.dispose();
}

Color _mix(Color a, Color b, double k) => Color.lerp(a, b, k.clamp(0.0, 1.0))!;

/// The living night sky behind every screen: a radial glow, 210 twinkling
/// stars that drift with the pointer, sparks, ripples, warp and fall, and the
/// "ghost finger" hints. Day sky (light mode) fades it to a pale morning.
///
/// Screens draw their own constellations with [layers] and put normal
/// widgets on top with [child].
class SkyScene extends StatefulWidget {
  const SkyScene({
    super.key,
    this.controller,
    this.layers = const [],
    this.onTick,
    this.child,
    this.onTapDown,
    this.background = true,
  });

  final SkyController? controller;
  final List<SkyPaint> layers;

  /// Called every frame before painting, with the step (1 = 16.7 ms).
  final void Function(double dt)? onTick;
  final Widget? child;

  /// Pointer down anywhere on the scene (after the ghost hints are told).
  final void Function(Offset local)? onTapDown;

  /// False draws only the layers (used for small canvases inside a screen).
  final bool background;

  @override
  State<SkyScene> createState() => _SkySceneState();
}

class _SkySceneState extends State<SkyScene> with SingleTickerProviderStateMixin {
  late SkyController _sky;
  late final Ticker _ticker;
  bool _ownsController = false;
  Duration _last = Duration.zero;
  bool _first = true;

  @override
  void initState() {
    super.initState();
    _attach();
    _ticker = createTicker(_onFrame)..start();
  }

  void _attach() {
    if (widget.controller != null) {
      _sky = widget.controller!;
    } else {
      _sky = SkyController();
      _ownsController = true;
    }
  }

  @override
  void didUpdateWidget(SkyScene oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      if (_ownsController) _sky.dispose();
      _ownsController = false;
      _attach();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final day = SkyTokens.of(context).day ? 1.0 : 0.0;
    _sky.dayTarget = day;
    if (_first) {
      _sky.day = day;
      _first = false;
    }
  }

  void _onFrame(Duration elapsed) {
    final step = (elapsed - _last).inMicroseconds / 1000;
    _last = elapsed;
    final dt = math.min(40, step) / 16.7;
    widget.onTick?.call(dt);
    _sky._tick(dt, elapsed.inMicroseconds / 1e6);
  }

  @override
  void dispose() {
    _ticker.dispose();
    if (_ownsController) _sky.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Keep dayTarget in step with the theme when it changes (Settings).
    _sky.dayTarget = SkyTokens.of(context).day ? 1 : 0;
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerHover: (e) => _sky.pointer = e.localPosition,
      onPointerMove: (e) => _sky.pointer = e.localPosition,
      onPointerDown: (e) {
        _sky
          ..pointer = e.localPosition
          ..pointerDown = true;
        _sky.ghost?.touch();
        widget.onTapDown?.call(e.localPosition);
      },
      onPointerUp: (_) => _sky.pointerDown = false,
      onPointerCancel: (_) => _sky.pointerDown = false,
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            child: CustomPaint(
              painter: _SkyPainter(_sky, widget.layers, widget.background),
              isComplex: true,
              willChange: true,
            ),
          ),
          ?widget.child,
        ],
      ),
    );
  }
}

class _SkyPainter extends CustomPainter {
  _SkyPainter(this.sky, this.layers, this.background) : super(repaint: sky);

  final SkyController sky;
  final List<SkyPaint> layers;
  final bool background;

  static final Paint _fill = Paint();
  static final Paint _stroke = Paint()..style = PaintingStyle.stroke;

  @override
  void paint(Canvas canvas, Size size) {
    sky._ensureStars(size);
    final w = size.width;
    final h = size.height;
    final d = sky.day;
    if (background) {
      final center = Offset(w * .58, h * .3);
      _fill.shader = ui.Gradient.radial(
        center,
        560 * sky.s,
        [_mix(Sky.bgGlow, Sky.dayBgGlow, d), _mix(Sky.bgMid, Sky.dayBgMid, d), _mix(Sky.bg, Sky.dayBg, d)],
        const [0, .6, 1],
      );
      canvas.drawRect(Offset.zero & size, _fill);
      _fill.shader = null;

      final ptr = sky.pointer;
      final px = ptr == null ? 0.0 : (ptr.dx - w / 2) * .025;
      final py = ptr == null ? 0.0 : (ptr.dy - h / 2) * .025;
      final starColor = d > .5 ? Sky.dayStar : const Color(0xFFFFFFFF);
      for (final s in sky._stars) {
        final x = s.x - px * s.z * 3;
        final y = s.y - py * s.z * 3;
        if (sky.fall) {
          s.vy += .25 * s.z * sky.dt;
          s.y += s.vy;
        }
        if (sky.warp > 0) {
          final dx = x - w / 2;
          final dy = y - h / 2;
          final k = 1 + sky.warp * s.z * .9;
          s.x = w / 2 + (s.x - w / 2) * (1 + sky.warp * .05 * s.z);
          s.y = h / 2 + (s.y - h / 2) * (1 + sky.warp * .05 * s.z);
          if ((s.x - w / 2).abs() > w || (s.y - h / 2).abs() > h) {
            s.x = w / 2 + (sky.rnd() - .5) * 60;
            s.y = h / 2 + (sky.rnd() - .5) * 60;
          }
          _stroke
            ..color = const Color(0xFFC9FFE8).withValues(alpha: (math.min(1, .3 + sky.warp) * s.z).clamp(0.0, 1.0))
            ..strokeWidth = s.z * 1.4;
          canvas.drawLine(Offset(x, y), Offset(w / 2 + dx * k, h / 2 + dy * k), _stroke);
          continue;
        }
        var a = (.3 + .4 * math.sin(sky.t * 1.5 + s.ph)) * s.z;
        if (ptr != null) {
          final dist = (ptr - Offset(x, y)).distance;
          if (dist < 90) a += (1 - dist / 90) * .8;
        }
        if (a <= 0) continue;
        _fill.color = starColor.withValues(alpha: math.min(1, a));
        final r = s.r * s.z * 1.6;
        canvas.drawRect(Rect.fromLTWH(x, y, r, r), _fill);
      }
    }

    for (final layer in layers) {
      layer(canvas, size, sky);
    }

    for (final p in sky.particles) {
      drawStar(canvas, p.x, p.y, 1 + p.life * 1.2, p.life,
          sprite: p.color == Sky.gold ? StarSprite.gold : null, day: d);
    }
    _stroke.strokeWidth = 1.5;
    for (final r in sky.ripples) {
      _stroke.color = (d > .5 ? Sky.dayStar : Sky.soft).withValues(alpha: r.life.clamp(0.0, 1.0));
      canvas.drawCircle(Offset(r.x, r.y), r.r, _stroke);
    }
    sky.ghost?.paint(canvas, size, day: d);
  }

  @override
  bool shouldRepaint(_SkyPainter oldDelegate) => true;
}
