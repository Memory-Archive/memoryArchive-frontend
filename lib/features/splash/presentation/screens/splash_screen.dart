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

/// Splash: stars fly together to spell "layaly". A tap scatters them and
/// the pointer pushes them aside. While the saved session is checked it says
/// "Opening your sky…". Logged in, the router then moves on to Home by
/// itself. Logged out, the splash stays and shows "Begin" (onboarding) and
/// "I already have a sky" (log in), like the design.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _Dot {
  _Dot(this.tx, this.ty, this.x, this.y, this.ph);

  final double tx;
  final double ty;
  double x;
  double y;
  double vx = 0;
  double vy = 0;
  final double ph;
  double free = 0;
}

class _SplashScreenState extends State<SplashScreen> {
  final _sky = SkyController();
  final List<_Dot> _dots = [];
  Size _builtFor = Size.zero;
  bool _building = false;

  @override
  void initState() {
    super.initState();
    _sky.hints([
      GhostHint(GhostKind.drag, [
        () => _d(50, 250),
        () => _d(200, 225),
        () => _d(345, 255),
      ], label: 'touch'),
      GhostHint(GhostKind.tap, [() => _d(195, 240)], label: 'tap'),
    ]);
  }

  Offset _d(double x, double y) {
    final size = _sky.size;
    return Offset(x * size.width / Sky.designWidth, y * size.height / Sky.designHeight);
  }

  @override
  void dispose() {
    _sky.dispose();
    super.dispose();
  }

  /// Samples the word "layaly" every 3 px, like the prototype.
  Future<void> _build(Size size) async {
    if (_building || size == _builtFor || size.isEmpty) return;
    _building = true;
    final w = size.width.floor();
    const h = 220;
    var fs = 92.0;
    TextPainter painter() => TextPainter(
          text: TextSpan(text: 'layaly', style: Sky.heading(size: fs, color: Colors.white, height: 1)),
          textDirection: TextDirection.ltr,
        )..layout();
    var tp = painter();
    while (tp.width > w - 40 && fs > 30) {
      fs -= 2;
      tp = painter();
    }
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final baseline = tp.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    tp.paint(canvas, Offset((w - tp.width) / 2, 150 - baseline));
    final image = recorder.endRecording().toImageSync(w, h);
    final data = await image.toByteData();
    image.dispose();
    if (!mounted || data == null) return;
    final top = 170 * size.height / Sky.designHeight;
    _dots.clear();
    for (var y = 0; y < h; y += 3) {
      for (var x = 0; x < w; x += 3) {
        if (data.getUint8((y * w + x) * 4 + 3) > 140) {
          _dots.add(_Dot(x.toDouble(), y + top, _sky.rnd() * size.width, _sky.rnd() * size.height, _sky.rnd() * 6.3));
        }
      }
    }
    _builtFor = size;
    _building = false;
  }

  void _scatter(Offset p) {
    for (final q in _dots) {
      final dx = q.x - p.dx;
      final dy = q.y - p.dy;
      final d = math.sqrt(dx * dx + dy * dy) + 8;
      final f = 2600 / (d * d + 400) * 9;
      q
        ..vx += dx / d * f + (_sky.rnd() - .5) * 3
        ..vy += dy / d * f + (_sky.rnd() - .5) * 3
        ..free = 50 + _sky.rnd() * 40;
    }
    _sky.burst(p, 24, speed: 5);
  }

  void _paint(Canvas canvas, Size size, SkyController sky) {
    if (size != _builtFor) _build(size);
    final dt = sky.dt;
    final link = Paint()
      ..color = Sky.mint
      ..strokeWidth = .6;
    for (var i = 0; i < _dots.length; i += 7) {
      final a = _dots[i];
      final b = _dots[(i + 37) % _dots.length];
      final d = (Offset(a.x, a.y) - Offset(b.x, b.y)).distance;
      if (d < 46) {
        link.color = Sky.mint.withValues(alpha: (1 - d / 46) * .35);
        canvas.drawLine(Offset(a.x, a.y), Offset(b.x, b.y), link);
      }
    }
    final ptr = sky.pointer;
    for (final q in _dots) {
      final k = q.free > 0 ? .004 : .045;
      if (q.free > 0) q.free -= dt;
      q
        ..vx += (q.tx - q.x) * k * dt
        ..vy += (q.ty - q.y) * k * dt;
      if (ptr != null) {
        final dx = q.x - ptr.dx;
        final dy = q.y - ptr.dy;
        final d = math.sqrt(dx * dx + dy * dy);
        if (d < 64 && d > .1) {
          final f = (1 - d / 64) * 2.4;
          q
            ..vx += dx / d * f * dt
            ..vy += dy / d * f * dt;
        }
      }
      final damp = math.pow(.86, dt).toDouble();
      q
        ..vx *= damp
        ..vy *= damp
        ..x += q.vx * dt
        ..y += q.vy * dt;
      final sp = math.min(1.0, math.sqrt(q.vx * q.vx + q.vy * q.vy) / 6);
      drawStar(canvas, q.x, q.y, .55 + sp * .9, .55 + .3 * math.sin(sky.t * 2 + q.ph) + sp * .4, day: sky.day);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return SkyPage(
      controller: _sky,
      layers: [_paint],
      onTapDown: _scatter,
      child: LayoutBuilder(
        builder: (context, box) => Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: 64 * box.maxHeight / Sky.designHeight,
              child: IgnorePointer(
                child: Text(
                  'ليالي · LAYALY',
                  textAlign: TextAlign.center,
                  style: Sky.body2(size: 12, color: tokens.muted, letterSpacing: 12 * .3),
                ),
              ),
            ),
            Positioned(
              left: 24,
              right: 24,
              top: 410 * box.maxHeight / Sky.designHeight,
              child: IgnorePointer(
                child: Rise(
                  delay: const Duration(milliseconds: 900),
                  child: Text(
                    'Every memory becomes a star.\nEvery place, a constellation.',
                    textAlign: TextAlign.center,
                    style: Sky.body2(size: 18, color: tokens.body, height: 1.45),
                  ),
                ),
              ),
            ),
            const Positioned(left: 24, right: 24, bottom: 44, child: _Bottom()),
          ],
        ),
      ),
    );
  }
}

/// The bottom of the splash: "Opening your sky…" while the saved session is
/// checked, then the two buttons once we know the user is logged out.
class _Bottom extends StatelessWidget {
  const _Bottom();

  @override
  Widget build(BuildContext context) {
    final session = getIt<SessionManager>();
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        if (session.status != SessionStatus.unauthenticated) return const Center(child: _Checking());
        return Rise(
          key: const ValueKey('splash-buttons'),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SkyButton(label: 'Begin', onPressed: () => context.go(AppRoutes.onboarding)),
              const SizedBox(height: 12),
              GhostButton(
                label: 'I already have a sky',
                expand: true,
                onPressed: () => context.go(AppRoutes.login),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// A quiet "opening your sky" while the saved session is checked.
class _Checking extends StatelessWidget {
  const _Checking();

  @override
  Widget build(BuildContext context) => Rise(
        delay: const Duration(milliseconds: 1500),
        child: Text('Opening your sky…', style: Sky.body2(size: 13, color: SkyTokens.of(context).muted)),
      );
}
