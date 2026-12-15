import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/helpers/date_format.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/sky/ghost_finger.dart';
import '../../../../core/sky/sky_page.dart';
import '../../../../core/sky/sky_scene.dart';
import '../../../../core/sky/sky_theme.dart';
import '../../../../core/sky/sky_widgets.dart';
import '../../../memories/data/local/memory_drafts_store.dart';

/// Drafts: "Stars waiting to be lit". Each unsaved memory is a dim star.
/// Tap one to see it (Finish or Delete), or hold it to warm it until it
/// glows. Flick one down to let it go. Deleting always gives a few seconds
/// to undo. Kept on this phone only.
class DraftsScreen extends StatefulWidget {
  const DraftsScreen({super.key});

  @override
  State<DraftsScreen> createState() => _DraftsScreenState();
}

class _Star {
  _Star(this.draft, this.home) : ph = math.Random().nextDouble() * 6;

  MemoryDraft draft;
  Offset home; // design frame
  Offset? pos; // screen
  Offset v = Offset.zero;
  double heat = 0, fade = 1, ph;
  bool drag = false, dead = false, ready = false;

  String get label {
    final title = draft.title.trim();
    if (title.isNotEmpty) return title;
    return draft.photoCount > 0 ? 'Untitled · ${draft.photoCount} photo${draft.photoCount == 1 ? '' : 's'}' : 'Untitled memory';
  }
}

class _DraftsScreenState extends State<DraftsScreen> {
  final _store = getIt<MemoryDraftsStore>();
  final _sky = SkyController();
  final List<_Star> _stars = [];
  _Star? _held, _sel;
  Offset? _last;

  // Tap or flick: where the finger went down, when, and how fast it moved.
  Offset? _downAt;
  Duration _downTime = Duration.zero;
  VelocityTracker? _tracker;

  /// A flick faster than this (logical px per second, downwards) lets go.
  static const double _flickSpeed = 700;
  String? _hint;
  String? _pendingId;
  Timer? _pendingTimer;

  static const _spots = [
    Offset(120, 320), Offset(270, 400), Offset(170, 520), Offset(300, 270),
    Offset(85, 450), Offset(255, 560), Offset(110, 610), Offset(320, 480),
  ];

  @override
  void initState() {
    super.initState();
    _store.addListener(_sync);
    _sync();
    _sky.hints([
      GhostHint(GhostKind.hold, [() => _firstAlive()?.pos], label: 'warm it'),
      GhostHint(GhostKind.flick, [
        () => _lastAlive()?.pos,
        () {
          final p = _lastAlive()?.pos;
          return p == null ? null : p + Offset(0, 240 * _sky.s);
        },
      ], label: 'let go', when: () => _alive.isNotEmpty),
    ], max: 5);
  }

  @override
  void dispose() {
    _store.removeListener(_sync);
    _pendingTimer?.cancel();
    final id = _pendingId;
    if (id != null) _store.delete(id);
    _sky.dispose();
    super.dispose();
  }

  Iterable<_Star> get _alive => _stars.where((s) => !s.dead);
  _Star? _firstAlive() => _alive.isEmpty ? null : _alive.first;
  _Star? _lastAlive() => _alive.isEmpty ? null : _alive.last;

  Offset _spot(int i) {
    if (i < _spots.length) return _spots[i];
    final r = math.Random(i);
    return Offset(60 + r.nextDouble() * 270, 250 + r.nextDouble() * 380);
  }

  void _sync() {
    final drafts = _store.drafts.where((d) => d.id != _pendingId).toList();
    final byId = {for (final s in _stars) s.draft.id: s};
    final next = <_Star>[];
    for (var i = 0; i < drafts.length; i++) {
      final d = drafts[i];
      final s = byId[d.id] ?? _Star(d, _spot(i));
      s
        ..draft = d
        ..home = _spot(i);
      next.add(s);
    }
    _stars
      ..removeWhere((s) => !s.dead && !next.contains(s))
      ..removeWhere((s) => next.contains(s))
      ..addAll(next);
    if (_sel != null && !_stars.contains(_sel)) _sel = null;
    if (mounted) setState(() {});
  }

  _Star? _pick(Offset p) {
    for (final s in _alive) {
      final q = s.pos;
      if (q != null && (q - p).distance < 40 * _sky.s) return s;
    }
    return null;
  }

  void _down(PointerDownEvent e) {
    final s = _pick(e.position);
    if (s == null) return;
    _held = s
      ..drag = true
      ..v = Offset.zero;
    _last = e.position;
    _downAt = e.position;
    _downTime = e.timeStamp;
    _tracker = VelocityTracker.withKind(e.kind)..addPosition(e.timeStamp, e.position);
  }

  void _move(PointerMoveEvent e) {
    final s = _held, last = _last;
    if (s == null || last == null) return;
    _tracker?.addPosition(e.timeStamp, e.position);
    s
      ..v = e.position - last
      ..pos = e.position;
    _last = e.position;
  }

  void _up(PointerEvent e) {
    final s = _held;
    if (s == null) return;
    s.drag = false;
    _held = null;
    // Speed over the last few moves, not just the last one: one move on a
    // 120 Hz screen is only a few pixels, so the old check rarely fired.
    final speed = e is PointerUpEvent ? (_tracker?.getVelocity().pixelsPerSecond.dy ?? 0) : 0.0;
    final tap = e is PointerUpEvent &&
        _downAt != null &&
        (e.position - _downAt!).distance < 12 &&
        e.timeStamp - _downTime < const Duration(milliseconds: 300);
    _tracker = null;
    _downAt = null;
    final bottom = _sky.at(0, 680).dy;
    if (speed > _flickSpeed || (s.pos?.dy ?? 0) > bottom) {
      _letGo(s);
    } else if (tap) {
      setState(() {
        _sel = s;
        _hint = null;
      });
    }
  }

  void _letGo(_Star s) {
    // Finish any earlier pending delete before starting a new one.
    _commitPending();
    s
      ..dead = true
      ..fade = 1;
    HapticFeedback.lightImpact();
    _pendingId = s.draft.id;
    _pendingTimer = Timer(const Duration(seconds: 5), _commitPending);
    setState(() {
      if (_sel == s) _sel = null;
      _hint = 'Let go. ${_alive.length} left.';
    });
  }

  void _commitPending() {
    _pendingTimer?.cancel();
    _pendingTimer = null;
    final id = _pendingId;
    _pendingId = null;
    if (id != null) _store.delete(id);
    if (mounted) setState(() {});
  }

  void _undo() {
    _pendingTimer?.cancel();
    _pendingTimer = null;
    final id = _pendingId;
    _pendingId = null;
    for (final s in _stars) {
      if (s.draft.id == id) {
        s
          ..dead = false
          ..fade = 1
          ..v = Offset.zero
          ..pos = _sky.at(s.home.dx, s.home.dy);
      }
    }
    setState(() => _hint = 'Back in your sky.');
  }

  void _paint(Canvas canvas, Size size, SkyController sky) {
    final dt = sky.dt, t = sky.t, u = sky.s;
    final body = SkyTokens.of(context).body;
    for (final d in _stars) {
      final home = sky.at(d.home.dx, d.home.dy);
      final p = d.pos ??= home;
      if (d.dead) {
        d.v = Offset(d.v.dx, d.v.dy + .6 * dt);
        d.pos = p + d.v * dt;
        d.fade -= .02 * dt;
        if (d.fade > 0) {
          drawStar(canvas, p.dx, p.dy, 2, d.fade * .5);
          sky.particles.add(SkyParticle(p.dx, p.dy, sky.rnd() - .5, -1)..life = d.fade * .5);
        }
        continue;
      }
      if (d.drag) {
        if (d.v.distance < 2) d.heat = math.min(1, d.heat + .012 * dt);
        if (d.heat >= 1 && !d.ready) {
          d.ready = true;
          sky.burst(p, 40, speed: 4, color: Sky.warm);
          HapticFeedback.mediumImpact();
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              setState(() {
                _sel = d;
                _hint = "It's glowing. Finish it below.";
              });
            }
          });
        }
      } else {
        d.pos = p + (home - p) * .1 * dt;
        if (!d.ready) d.heat *= math.pow(.99, dt).toDouble();
      }
      final q = d.pos!;
      final flick = sky.rnd() < .03 && !d.ready ? .5 : 0.0;
      final a = (.25 + d.heat * .75 - flick + math.sin(t * 7 + d.ph) * .05).clamp(0.0, 1.0);
      // Dashed halo.
      final ring = Paint()
        ..style = PaintingStyle.stroke
        ..color = (d.heat > .5 ? Sky.warm : Sky.muted).withValues(alpha: .4);
      final rr = (22 + d.heat * 10) * u;
      for (var k = 0; k < 24; k++) {
        canvas.drawArc(Rect.fromCircle(center: q, radius: rr), k * math.pi / 12, .08, false, ring);
      }
      if (d.heat > 0) {
        final g = Rect.fromCircle(center: q, radius: 60 * d.heat * u + .1);
        canvas.drawRect(
            g,
            Paint()
              ..shader = RadialGradient(colors: [
                Color.fromRGBO(255, 190, 110, .5 * d.heat),
                const Color.fromRGBO(255, 190, 110, 0),
              ]).createShader(g));
      }
      drawStar(canvas, q.dx, q.dy, 1.6 + d.heat * 3.5, a);
      drawSkyText(canvas, d.label, q + Offset(0, 46 * u), Sky.body2(size: 12, weight: FontWeight.w600, color: body),
          align: TextAlign.center, alpha: .5 + d.heat * .5, maxWidth: 170);
      if (d.drag && d.heat < 1) {
        canvas.drawArc(
            Rect.fromCircle(center: q, radius: 30 * u),
            -math.pi / 2,
            d.heat * math.pi * 2,
            false,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.5
              ..color = Sky.warm);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    final count = _alive.length;
    final sel = _sel;
    return SkyPage(
      controller: _sky,
      layers: [_paint],
      child: Stack(
        children: [
          Positioned.fill(
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: _down,
              onPointerMove: _move,
              onPointerUp: _up,
              onPointerCancel: _up,
            ),
          ),
          Positioned(
            left: 22,
            right: 22,
            top: 22,
            child: Row(
              children: [
                GhostButton.round(
                  symbol: '←',
                  tooltip: 'Back',
                  onPressed: () => context.canPop() ? context.pop() : context.go(AppRoutes.profile),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text('DRAFTS · $count · ON THIS PHONE',
                      overflow: TextOverflow.ellipsis, style: Sky.label(color: tokens.muted).copyWith(letterSpacing: 12 * .16)),
                ),
              ],
            ),
          ),
          Positioned(
            left: 22,
            right: 22,
            top: 78,
            child: const IgnorePointer(child: SkyHeading(before: 'Stars waiting\nto be ', accent: 'lit', size: 36)),
          ),
          if (count == 0 && _pendingId == null)
            const Positioned(
              left: 22,
              right: 22,
              top: 260,
              child: SkyMessage(title: 'All caught up', symbol: '✓', message: 'No unfinished memories. Drafts stay on this phone until you finish or delete them.'),
            ),
          if (_hint != null && sel == null)
            Positioned(
              left: 0,
              right: 0,
              bottom: 130,
              child: Center(
                child: Rise(
                  key: ValueKey(_hint),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SkyChip(_hint!),
                      if (_pendingId != null) ...[
                        const SizedBox(width: 8),
                        SkyChip('Undo', onTap: _undo, highlight: true),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          if (sel != null)
            Positioned(
              left: 22,
              right: 22,
              bottom: 40,
              child: Rise(
                key: ValueKey(sel.draft.id),
                child: GlassCard(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(sel.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: Sky.body2(size: 15, weight: FontWeight.w700, color: tokens.fg)),
                            const SizedBox(height: 2),
                            Text(
                              sel.draft.missing.isEmpty
                                  ? 'Warm and ready · finish it now'
                                  : 'Needs ${sel.draft.missing.join(' and ')} · saved ${AppDateFormat.shortDate(sel.draft.updatedAt)}',
                              style: Sky.body2(size: 13, color: tokens.muted),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      GhostButton(
                        label: 'Delete',
                        height: 44,
                        onPressed: () => _letGo(sel),
                      ),
                      const SizedBox(width: 8),
                      SkyButton(
                        label: 'Finish',
                        expand: false,
                        height: 44,
                        onPressed: () => context.push(AppRoutes.continueDraftPath(sel.draft.id)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
