import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/helpers/date_format.dart';
import '../../../../core/networking/api_result.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/session/session_manager.dart';
import '../../../../core/sky/ghost_finger.dart';
import '../../../../core/sky/sky_images.dart';
import '../../../../core/sky/sky_page.dart';
import '../../../../core/sky/sky_scene.dart';
import '../../../../core/sky/sky_theme.dart';
import '../../../../core/sky/sky_widgets.dart';
import '../../../../core/widgets/app_bottom_nav.dart';
import '../../../../core/widgets/app_image.dart';
import '../../../memories/data/local/memory_drafts_store.dart';
import '../../../memories/domain/entities/memory.dart';
import '../../../places/domain/entities/place.dart';
import '../../../places/domain/repositories/places_repository.dart';
import '../cubit/home_cubit.dart';

/// Home: "Touch your sky". Every memory is a star, grouped by place into
/// constellations. Drag to fly, pinch or scroll to zoom, tap a place to fly
/// inside it (its memories orbit and can be opened), hold anywhere to start
/// a new memory or place. Places you want to go and haven't written about
/// yet are seeds.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _CStar {
  _CStar(this.dx, this.dy, this.r, this.ph);

  final double dx, dy, r, ph;
  double ox = 0, oy = 0;
}

class _Cluster {
  _Cluster({required this.name, required this.x, required this.y, required this.memories, this.placeId, this.seed = false});

  final String name;
  final String? placeId;
  final double x, y;
  final List<Memory> memories;
  final bool seed;
  final List<_CStar> stars = [];
  final List<(int, int)> links = [];

  int get count => memories.length;
  double get radius => 26 + math.sqrt(stars.length) * 11;
}

class _Pending {
  _Pending(this.wx, this.wy, this.cluster);

  final double wx, wy;
  final _Cluster? cluster;
  final DateTime born = DateTime.now();
}

enum _Mode { sky, fly, orbit }

class _HomeScreenState extends State<HomeScreen> {
  final _sky = SkyController();
  final SkyImages _images = SkyImages();
  final _rand = math.Random(7);

  List<_Cluster> _clusters = [];
  List<SavedPlace> _seeds = [];
  Object? _builtFrom;

  // Camera, in the design frame (390 wide).
  double _camX = 0, _camY = 0, _camVX = 0, _camVY = 0, _camS = 1;

  // Pointers.
  final Map<int, Offset> _pointers = {};
  Offset? _last;
  Offset? _downAt;
  DateTime? _downTime;
  double _moved = 0;
  bool _planted = false;
  double? _pinchStart;
  double _pinchScale = 1;
  Timer? _holdTimer;

  _Mode _mode = _Mode.sky;
  _Cluster? _focus;
  double _orbitT = 0;
  double _orbitDir = 0;
  double _spin = 0, _spinV = 0;

  _Pending? _pending;
  Memory? _selected;
  String? _toast;
  int _toastKey = 0;
  Timer? _toastTimer;

  @override
  void initState() {
    super.initState();
    _loadSeeds();
    _sky.hints([
      GhostHint(GhostKind.drag, [() => _sky.at(90, 720), () => _sky.at(270, 600)], label: 'fly', when: () => _mode == _Mode.sky),
      GhostHint(GhostKind.tap, [() => _clusters.isEmpty ? null : _scr(_clusters.first.x, _clusters.first.y)],
          label: 'visit', when: () => _mode == _Mode.sky && _clusters.isNotEmpty),
      GhostHint(GhostKind.hold, [() => _sky.at(110, 250)], label: 'new', when: () => _mode == _Mode.sky),
      GhostHint(GhostKind.drag, [() => _sky.at(100, 430), () => _sky.at(290, 430)],
          label: 'spin', when: () => _mode == _Mode.orbit),
    ], max: 7);
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    _toastTimer?.cancel();
    _images.dispose();
    _sky.dispose();
    super.dispose();
  }

  /// Places the user wants to go but hasn't written about show as seeds.
  Future<void> _loadSeeds() async {
    final result = await getIt<PlacesRepository>().getSavedPlaces(limit: 30, status: PlaceStatus.planned);
    if (!mounted) return;
    if (result case ApiSuccess(:final data)) {
      setState(() {
        _seeds = data.items;
        _builtFrom = null;
      });
    }
  }

  Future<void> _refresh() async {
    await context.read<HomeCubit>().refresh();
    await _loadSeeds();
  }

  Future<void> _open(String location) async {
    await context.push(location);
    if (mounted) unawaited(_refresh());
  }

  // ── Building the constellations ─────────────────────────────────────

  static const _slots = [
    [190.0, 360.0], [300.0, 560.0], [85.0, 520.0], [185.0, 660.0], [320.0, 250.0], //
    [80.0, 250.0], [330.0, 730.0], [60.0, 740.0], [200.0, 170.0], [195.0, 860.0],
  ];

  Offset _slot(int i) {
    if (i < _slots.length) return Offset(_slots[i][0], _slots[i][1]);
    final a = i * 2.4, r = 260 + (i - _slots.length) * 34.0;
    return Offset(195 + math.cos(a) * r, 450 + math.sin(a) * r);
  }

  void _build(List<Memory> memories) {
    final key = Object.hash(Object.hashAll(memories.map((m) => m.id)), Object.hashAll(_seeds.map((s) => s.id)));
    if (_builtFrom == key) return;
    _builtFrom = key;
    final groups = <String, List<Memory>>{};
    final ids = <String, String?>{};
    for (final m in memories) {
      final name = (m.placeName?.trim().isNotEmpty ?? false) ? m.placeName!.trim() : 'Somewhere';
      groups.putIfAbsent(name, () => []).add(m);
      ids[name] ??= m.placeId;
    }
    final names = groups.keys.toList()..sort((a, b) => groups[b]!.length.compareTo(groups[a]!.length));
    final seeds = _seeds.where((s) => !groups.containsKey(s.name)).toList();
    final clusters = <_Cluster>[];
    var i = 0;
    for (final name in names) {
      final at = _slot(i++);
      clusters.add(_Cluster(name: name, placeId: ids[name], x: at.dx, y: at.dy, memories: groups[name]!));
    }
    for (final s in seeds) {
      final at = _slot(i++);
      clusters.add(_Cluster(name: s.name, placeId: s.place.id, x: at.dx, y: at.dy, memories: const [], seed: true));
    }
    for (final c in clusters) {
      final show = math.min(c.count, 14);
      final r = 26 + math.sqrt(show) * 11;
      for (var k = 0; k < show; k++) {
        final a = _rand.nextDouble() * 6.28, d = k == 0 ? 0.0 : (.35 + _rand.nextDouble() * .65) * r;
        c.stars.add(_CStar(math.cos(a) * d, math.sin(a) * d * .85, k == 0 ? 3.2 : 1.6 + _rand.nextDouble() * 1.4, _rand.nextDouble() * 6.28));
      }
      for (var k = 1; k < c.stars.length; k++) {
        var best = 0;
        var bd = double.infinity;
        for (var j = 0; j < k; j++) {
          final d = math.sqrt(math.pow(c.stars[k].dx - c.stars[j].dx, 2).toDouble() + math.pow(c.stars[k].dy - c.stars[j].dy, 2).toDouble());
          if (d < bd) {
            bd = d;
            best = j;
          }
        }
        c.links.add((k, best));
      }
    }
    _clusters = clusters;
  }

  // ── Coordinates ─────────────────────────────────────────────────────

  double get _u => _sky.s;

  /// World (design frame) to screen.
  Offset _scr(double wx, double wy) {
    final size = _sky.size;
    return Offset(((wx - _camX - 195) * _camS + 195) * _u, (wy - _camY - 422) * _camS * _u + size.height / 2);
  }

  /// Screen to world.
  Offset _world(Offset p) {
    final size = _sky.size;
    return Offset((p.dx / _u - 195) / _camS + 195 + _camX, (p.dy - size.height / 2) / _u / _camS + 422 + _camY);
  }

  Offset get _orbitCenter => Offset(_sky.size.width / 2, _sky.ay(430));

  ({Offset at, double a}) _orbitPos(int i, int n, double t) {
    final ring = i < 3 ? 0 : (i < 7 ? 1 : 2);
    final radius = const [88.0, 142.0, 184.0][ring] * _u;
    final count = ring == 0 ? math.min(3, n) : (ring == 1 ? math.min(4, n - 3) : n - 7);
    final k = ring == 0 ? i : (ring == 1 ? i - 3 : i - 7);
    final a = (k / math.max(1, count)) * 6.283 + _spin * (ring.isOdd ? -1 : 1) + t * (ring == 1 ? -.12 : .16);
    final c = _orbitCenter;
    return (at: Offset(c.dx + math.cos(a) * radius, c.dy + math.sin(a) * radius * .62), a: a);
  }

  static double _ease(double t) => t < .5 ? 4 * t * t * t : 1 - math.pow(-2 * t + 2, 3).toDouble() / 2;

  // ── Actions ─────────────────────────────────────────────────────────

  void _showToast(String text) {
    _toastTimer?.cancel();
    setState(() {
      _toast = text;
      _toastKey++;
    });
    _toastTimer = Timer(const Duration(milliseconds: 2600), () {
      if (mounted) setState(() => _toast = null);
    });
  }

  void _flyIn(_Cluster c, Offset at) {
    if (c.memories.isEmpty) {
      _showToast('${c.name} is still a seed. Your first memory there will light it.');
      _sky.burst(at, 26);
      return;
    }
    HapticFeedback.selectionClick();
    setState(() {
      _mode = _Mode.fly;
      _focus = c;
      _orbitT = 0;
      _orbitDir = 1;
      _spin = 0;
      _spinV = 0;
      _selected = null;
      _pending = null;
    });
  }

  void _flyOut() {
    if (_mode == _Mode.sky) return;
    setState(() {
      _orbitDir = -1;
      _selected = null;
    });
  }

  void _plant(Offset p) {
    final w = _world(p);
    _Cluster? best;
    var bd = 150.0;
    for (final c in _clusters) {
      final d = (Offset(c.x, c.y) - w).distance;
      if (d < bd) {
        bd = d;
        best = c;
      }
    }
    _sky.burst(p, 18);
    HapticFeedback.mediumImpact();
    setState(() {
      _pending = _Pending(w.dx, w.dy, best);
      _selected = null;
    });
  }

  void _unplant() {
    final p = _pending;
    if (p != null) {
      final s = _scr(p.wx, p.wy);
      for (var i = 0; i < 10; i++) {
        _sky.particles.add(SkyParticle(s.dx, s.dy, (_sky.rnd() - .5) * 1.5, 1 + _sky.rnd() * 2)..life = .7);
      }
    }
    setState(() => _pending = null);
  }

  void _writePending() {
    final c = _pending?.cluster;
    setState(() => _pending = null);
    if (c == null) {
      _open(AppRoutes.addPlace);
    } else if (c.placeId != null && c.name != 'Somewhere') {
      _open(AppRoutes.createMemoryAtPlacePath(c.placeId!, c.name));
    } else {
      _open(AppRoutes.createMemory);
    }
  }

  // ── Pointer handling ────────────────────────────────────────────────

  void _down(PointerDownEvent e) {
    _pointers[e.pointer] = e.position;
    _camVX = _camVY = 0;
    _spinV = 0;
    if (_pointers.length == 2) {
      _holdTimer?.cancel();
      _moved = 999;
      final pts = _pointers.values.toList();
      _pinchStart = (pts[0] - pts[1]).distance;
      _pinchScale = _camS;
      return;
    }
    _last = e.position;
    _downAt = e.position;
    _downTime = DateTime.now();
    _moved = 0;
    _planted = false;
    _holdTimer?.cancel();
    if (_mode == _Mode.sky) {
      _holdTimer = Timer(const Duration(milliseconds: 550), () {
        if (mounted && _pointers.length == 1 && _moved < 8) {
          _planted = true;
          _plant(_last ?? e.position);
        }
      });
    }
  }

  void _move(PointerMoveEvent e) {
    if (!_pointers.containsKey(e.pointer)) return;
    _pointers[e.pointer] = e.position;
    if (_pointers.length >= 2 && _pinchStart != null && _mode == _Mode.sky) {
      final pts = _pointers.values.toList();
      _camS = (_pinchScale * (pts[0] - pts[1]).distance / _pinchStart!).clamp(.6, 2.2);
      return;
    }
    final last = _last ?? e.position;
    final dx = (e.position.dx - last.dx) / _u, dy = (e.position.dy - last.dy) / _u;
    _moved += (e.position - last).distance;
    if (_mode == _Mode.sky) {
      _camX -= dx / _camS;
      _camY -= dy / _camS;
      _camVX = -dx / _camS;
      _camVY = -dy / _camS;
    } else if (_mode == _Mode.orbit) {
      _spin += dx * .01;
      _spinV = dx * .01;
    }
    _last = e.position;
  }

  void _up(PointerEvent e) {
    _pointers.remove(e.pointer);
    _holdTimer?.cancel();
    if (_pointers.isNotEmpty) {
      _last = _pointers.values.first;
      return;
    }
    _pinchStart = null;
    final tap = _downAt != null &&
        _moved < 8 &&
        !_planted &&
        e is PointerUpEvent &&
        DateTime.now().difference(_downTime ?? DateTime.now()).inMilliseconds < 500;
    _downAt = null;
    if (!tap) return;
    final p = e.position;
    if (_mode == _Mode.sky) {
      _Cluster? hit;
      var hd = double.infinity;
      for (final c in _clusters) {
        final d = (_scr(c.x, c.y) - p).distance;
        if (d < 60 * _u * math.max(1, _camS) && d < hd) {
          hd = d;
          hit = c;
        }
      }
      if (hit != null) {
        _flyIn(hit, p);
      } else {
        _sky.burst(p, 10);
      }
    } else if (_mode == _Mode.orbit && _focus != null) {
      final mems = _orbitMemories;
      var hit = -1;
      var hd = double.infinity;
      for (var i = 0; i < mems.length; i++) {
        final d = (_orbitPos(i, mems.length, _sky.t).at - p).distance;
        if (d < 34 * _u && d < hd) {
          hd = d;
          hit = i;
        }
      }
      if (hit >= 0) {
        _sky.burst(_orbitPos(hit, mems.length, _sky.t).at, 18);
        HapticFeedback.selectionClick();
        setState(() => _selected = mems[hit]);
      }
    }
  }

  void _signal(PointerSignalEvent e) {
    if (e is PointerScrollEvent && _mode == _Mode.sky) {
      _camS = (_camS * (e.scrollDelta.dy < 0 ? 1.08 : .93)).clamp(.6, 2.2);
    }
  }

  List<Memory> get _orbitMemories => (_focus?.memories ?? const <Memory>[]).take(12).toList();

  // ── Drawing ─────────────────────────────────────────────────────────

  void _paint(Canvas canvas, Size size, SkyController sky) {
    final dt = sky.dt;
    final t = sky.t;
    final day = sky.day > .5;
    final pointer = sky.pointer;
    final touching = pointer != null && _mode == _Mode.sky;
    final down = _pointers.isNotEmpty;

    if (!down) {
      _camX += _camVX * dt;
      _camY += _camVY * dt;
      _camVX *= math.pow(.93, dt).toDouble();
      _camVY *= math.pow(.93, dt).toDouble();
      _spin += _spinV * dt;
      _spinV *= math.pow(.95, dt).toDouble();
    }
    if (_mode != _Mode.sky) {
      _orbitT = (_orbitT + _orbitDir * dt * 16.7 / 900).clamp(0.0, 1.0);
      if (_orbitT >= 1 && _mode == _Mode.fly) _mode = _Mode.orbit;
      if (_orbitT <= 0 && _orbitDir < 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            setState(() {
              _mode = _Mode.sky;
              _focus = null;
            });
          }
        });
      }
    }
    final k = _ease(_orbitT);
    final line = day ? Sky.dayStar : Sky.mint;
    final u = _u;

    for (final c in _clusters) {
      final fade = _focus != null ? 1 - k : 1.0;
      if (fade <= .01) continue;
      final center = _scr(c.x, c.y);
      final pts = <Offset>[];
      for (final s in c.stars) {
        final base = _scr(c.x + s.dx, c.y + s.dy);
        var tx = 0.0, ty = 0.0;
        if (touching) {
          final d = (pointer - base).distance;
          if (d < 120) {
            final f = (1 - d / 120) * 14;
            tx = (pointer.dx - base.dx) / (d == 0 ? 1 : d) * f;
            ty = (pointer.dy - base.dy) / (d == 0 ? 1 : d) * f;
          }
        }
        s.ox += (tx - s.ox) * math.min(1, .12 * dt);
        s.oy += (ty - s.oy) * math.min(1, .12 * dt);
        pts.add(base + Offset(s.ox, s.oy));
      }
      final linkPaint = Paint()
        ..strokeWidth = 1
        ..color = line.withValues(alpha: .32 * fade);
      for (final (a, b) in c.links) {
        canvas.drawLine(pts[a], pts[b], linkPaint);
      }
      if (c.stars.isEmpty) {
        final ring = Paint()
          ..style = PaintingStyle.stroke
          ..color = line.withValues(alpha: ((.4 + .3 * math.sin(t * 2)) * fade).clamp(0.0, 1.0));
        for (var i = 0; i < 9; i++) {
          canvas.drawArc(Rect.fromCircle(center: center, radius: 10 * u), i * .698, .35, false, ring);
        }
      }
      for (var i = 0; i < c.stars.length; i++) {
        final s = c.stars[i];
        var bright = .75 + .25 * math.sin(t * 2 + s.ph);
        if (touching) {
          final d = (pointer - pts[i]).distance;
          if (d < 120) bright += (1 - d / 120) * .8;
        }
        drawStar(canvas, pts[i].dx, pts[i].dy, s.r * _camS * u, math.min(1, bright) * fade, day: sky.day);
      }
      if (touching) {
        final reach = Paint()..strokeWidth = 1;
        for (final p in pts) {
          final d = (pointer - p).distance;
          if (d < 120) {
            canvas.drawLine(pointer, p, reach..color = (day ? Sky.dayStar : Sky.softer).withValues(alpha: (1 - d / 120) * .7));
          }
        }
      }
      final labelY = center.dy + (c.radius * .85 + 18) * _camS * u;
      drawSkyText(canvas, c.name, Offset(center.dx, labelY),
          Sky.heading(size: 15, color: c.seed ? line : (day ? Sky.dayText : Sky.text), height: 1),
          alpha: .9 * fade, maxWidth: 160);
      drawSkyText(canvas, c.seed ? 'seed · want to go' : (c.count == 1 ? '1 memory' : '${c.count} memories'),
          Offset(center.dx, center.dy + (c.radius * .85 + 33) * _camS * u),
          Sky.body2(size: 11, color: day ? Sky.dayMuted : Sky.muted), alpha: .9 * fade);
    }

    // Orbit: the place's memories circle around it.
    final focus = _focus;
    if (focus != null && k > 0) {
      final oc = _orbitCenter;
      drawStar(canvas, oc.dx, oc.dy, (26 + k * 10) / 7 * 1.6 * u, k, day: sky.day);
      final ring = Paint()
        ..style = PaintingStyle.stroke
        ..color = line.withValues(alpha: .14 * k);
      for (final r in const [88.0, 142.0, 184.0]) {
        canvas.drawOval(Rect.fromCenter(center: oc, width: r * 2 * u, height: r * 1.24 * u), ring);
      }
      final mems = _orbitMemories;
      final start = _scr(focus.x, focus.y);
      for (var i = 0; i < mems.length; i++) {
        final o = _orbitPos(i, mems.length, t);
        final p = Offset.lerp(start, o.at, k)!;
        final depth = .75 + .25 * math.sin(o.a);
        final side = (26 + 10 * depth) * k * u;
        drawStar(canvas, p.dx, p.dy, 3 * depth * u, k, day: sky.day);
        final image = _images.image(mems[i].coverImage);
        final rect = Rect.fromCenter(center: p, width: side, height: side);
        if (side > 2) {
          if (image != null) {
            canvas.saveLayer(rect.inflate(2), Paint()..color = Color.fromRGBO(255, 255, 255, k * (.6 + .4 * depth)));
            drawCover(canvas, image, rect);
            canvas.restore();
          } else {
            canvas.drawRect(rect, Paint()..color = (day ? Sky.dayBgGlow : Sky.bgGlow).withValues(alpha: k));
          }
          canvas.drawRect(
              rect,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1.5
                ..color = (_selected?.id == mems[i].id ? Sky.gold : line).withValues(alpha: k));
        }
      }
    }

    // The memory being planted.
    final pend = _pending;
    if (pend != null && _mode == _Mode.sky) {
      final p = _scr(pend.wx, pend.wy);
      final age = DateTime.now().difference(pend.born).inMilliseconds / 1000;
      final dash = Paint()
        ..style = PaintingStyle.stroke
        ..color = (day ? Sky.dayStar : Sky.soft).withValues(alpha: .7);
      if (pend.cluster != null) {
        final c = _scr(pend.cluster!.x, pend.cluster!.y);
        final dir = c - p;
        final len = dir.distance;
        if (len > 0) {
          final step = dir / len;
          final offset = (age * 20) % 9;
          for (var d = offset; d < len; d += 9) {
            canvas.drawLine(p + step * d, p + step * math.min(len, d + 3), dash..color = dash.color.withValues(alpha: .45));
          }
        }
      }
      final r = (16 + math.sin(age * 3) * 2) * u;
      for (var i = 0; i < 14; i++) {
        canvas.drawArc(Rect.fromCircle(center: p, radius: r), i * .449, .14, false, dash..color = dash.color.withValues(alpha: .7));
      }
      drawStar(canvas, p.dx, p.dy, 1.6 * u, .35 + math.sin(age * 6) * .08, day: sky.day);
    }

    // The finger is a soft light, and holding fills a ring.
    if (touching) {
      drawStar(canvas, pointer.dx, pointer.dy, down ? 3.4 : 2.2, .55, day: sky.day);
      if (down && _moved < 8 && !_planted && _downTime != null && _pointers.length == 1) {
        final p = math.min(1.0, DateTime.now().difference(_downTime!).inMilliseconds / 550);
        canvas.drawArc(
            Rect.fromCircle(center: pointer, radius: 22),
            -1.57,
            p * 6.28,
            false,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2
              ..color = line.withValues(alpha: .9));
      }
    }
  }

  // ── Widgets ─────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return BlocBuilder<HomeCubit, HomeState>(
      builder: (context, state) {
        if (state is HomeLoaded) _build(state.recent);
        final loaded = state is HomeLoaded ? state : null;
        final orbit = _mode != _Mode.sky && _focus != null;
        final starCount = loaded?.recent.length ?? 0;
        final placeCount = _clusters.where((c) => !c.seed).length;
        final topRight = orbit
            ? '${_focus!.count} ${_focus!.count == 1 ? 'STAR' : 'STARS'}'
            : '$starCount ${starCount == 1 ? 'STAR' : 'STARS'} · $placeCount ${placeCount == 1 ? 'PLACE' : 'PLACES'}';
        final onThisDay = loaded?.onThisDay;
        final thenNow = loaded?.thenNow;
        final user = getIt<SessionManager>().user;
        return SkyPage(
          controller: _sky,
          layers: [_paint],
          tab: AppTab.home,
          child: Stack(
            children: [
              Positioned.fill(
                child: Semantics(
                  label: 'Your memories as an interactive sky. Drag to move, tap a place to fly in, hold to start a new memory.',
                  child: Listener(
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: _down,
                    onPointerMove: _move,
                    onPointerUp: _up,
                    onPointerCancel: _up,
                    onPointerSignal: _signal,
                  ),
                ),
              ),
              Positioned(
                left: 22,
                right: 22,
                top: 18,
                child: IgnorePointer(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text.rich(TextSpan(children: [
                            TextSpan(text: 'layaly', style: Sky.heading(size: 18, color: tokens.fg, height: 1).copyWith(letterSpacing: -.36)),
                            TextSpan(text: '.', style: Sky.heading(size: 18, color: tokens.accent, height: 1)),
                          ])),
                          const Spacer(),
                          Text(loaded == null ? '' : topRight, style: Sky.label(color: tokens.muted).copyWith(letterSpacing: 12 * .16)),
                        ],
                      ),
                      const SizedBox(height: 18),
                      if (!orbit && user != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text('${AppDateFormat.greeting(DateTime.now())}, ${user.firstName}',
                              style: Sky.body2(size: 13, color: tokens.muted)),
                        ),
                      SkyHeading(before: orbit ? 'Inside\n' : 'Touch your\n', accent: orbit ? _focus!.name : 'sky', size: 40),
                    ],
                  ),
                ),
              ),
              if (!orbit)
                Positioned(
                  left: 22,
                  top: 140,
                  child: const _DraftsChip(),
                ),
              if (orbit)
                Positioned(
                  right: 18,
                  top: 74,
                  child: GhostButton(label: '← Whole sky', height: 40, onPressed: _flyOut),
                ),
              // Search your memories: opens the Timeline with the box focused.
              if (!orbit)
                Positioned(
                  right: 18,
                  top: 74,
                  child: _SearchButton(onPressed: () => context.go(AppRoutes.timelineSearch)),
                ),
              if (_toast != null)
                Positioned(
                  left: 24,
                  right: 24,
                  top: 150,
                  child: IgnorePointer(
                    child: Center(
                      child: Rise(
                        key: ValueKey(_toastKey),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          decoration: BoxDecoration(
                            color: tokens.accent.withValues(alpha: .16),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: tokens.accent.withValues(alpha: .45)),
                          ),
                          child: Text(_toast!, textAlign: TextAlign.center, style: Sky.body2(size: 13, color: tokens.fg)),
                        ),
                      ),
                    ),
                  ),
                ),
              if (state is HomeLoading) const Center(child: SkyLoader()),
              if (state is HomeFailure)
                Positioned(
                  left: 24,
                  right: 24,
                  bottom: skyNavSpace + 30,
                  child: SkyMessage(
                    symbol: '✧',
                    title: "Your sky didn't load",
                    message: state.error.message,
                    action: 'Try again',
                    onAction: () => context.read<HomeCubit>().load(),
                  ),
                ),
              if (loaded != null && loaded.recent.isEmpty && _pending == null)
                Positioned(
                  left: 24,
                  right: 24,
                  bottom: skyNavSpace + 30,
                  child: Rise(
                    child: GlassCard(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(loaded.memoriesComingSoon ? 'Memories are coming soon' : 'Your sky is waiting',
                              style: Sky.heading(size: 22, color: tokens.fg, height: 1.1)),
                          const SizedBox(height: 6),
                          Text(
                            loaded.memoriesComingSoon
                                ? 'Saving and viewing memories will work here as soon as that part of the app is ready.'
                                : 'Tap + or hold anywhere on the sky to light your first star.',
                            style: Sky.body2(size: 14, color: tokens.muted, height: 1.45),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              if (_pending != null && !orbit)
                Positioned(left: 16, right: 16, bottom: 140, child: _PendingCard(
                  key: ValueKey(_pending),
                  question: _pending!.cluster == null ? 'A new place here?' : 'A new memory in ${_pending!.cluster!.name}?',
                  action: _pending!.cluster == null ? 'Add place' : 'Write it',
                  onAction: _writePending,
                  onCancel: _unplant,
                )),
              if (_selected != null && orbit)
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 140,
                  child: _SelectedCard(
                    key: ValueKey(_selected!.id),
                    memory: _selected!,
                    onOpen: () => _open(AppRoutes.memoryDetailsPath(_selected!.id)),
                    onClose: () => setState(() => _selected = null),
                  ),
                ),
              if (onThisDay != null && !orbit && _pending == null && _selected == null)
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 140,
                  child: _OnThisDayCard(memory: onThisDay, onTap: () => _open(AppRoutes.memoryDetailsPath(onThisDay.id))),
                ),
              // Then & Now, made by the app like "On this day". Sits above
              // the "On this day" card when both show.
              if (thenNow != null && !orbit && _pending == null && _selected == null)
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: onThisDay == null ? 140 : 240,
                  child: _ThenNowCard(thenNow: thenNow, onTap: () => _open(AppRoutes.thenNowPath(thenNow.savedPlaceId))),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// "2 unfinished memories ›". Drafts live on this phone, so this shows even
/// when the server list can't load. Hidden when there are none.
class _DraftsChip extends StatelessWidget {
  const _DraftsChip();

  @override
  Widget build(BuildContext context) {
    final drafts = getIt<MemoryDraftsStore>();
    return ListenableBuilder(
      listenable: drafts,
      builder: (context, _) {
        if (drafts.count == 0) return const SizedBox.shrink();
        final n = drafts.count;
        return SkyChip(
          '✎ ${n == 1 ? '1 unfinished memory' : '$n unfinished memories'} ›',
          highlight: true,
          onTap: () => context.push(AppRoutes.drafts),
        );
      },
    );
  }
}

class _PendingCard extends StatelessWidget {
  const _PendingCard({super.key, required this.question, required this.action, required this.onAction, required this.onCancel});

  final String question;
  final String action;
  final VoidCallback onAction;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return Rise(
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        decoration: BoxDecoration(
          color: tokens.day ? const Color(0xEBFFFFFF) : const Color(0xEB0D161E),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: tokens.accent.withValues(alpha: .55)),
        ),
        child: Row(
          children: [
            Text('✧', style: TextStyle(fontSize: 18, color: (tokens.day ? tokens.accent : Sky.soft).withValues(alpha: .7))),
            const SizedBox(width: 10),
            Expanded(child: Text(question, style: Sky.heading(size: 17, color: tokens.fg, height: 1.15).copyWith(letterSpacing: -.3))),
            const SizedBox(width: 10),
            SkyButton(label: action, height: 38, expand: false, onPressed: onAction),
            const SizedBox(width: 8),
            _RoundClose(onTap: onCancel, tooltip: 'Never mind'),
          ],
        ),
      ),
    );
  }
}

class _RoundClose extends StatelessWidget {
  const _RoundClose({required this.onTap, required this.tooltip, this.size = 38});

  final VoidCallback onTap;
  final String tooltip;
  final double size;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return Semantics(
      button: true,
      label: tooltip,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(shape: BoxShape.circle, color: tokens.fg.withValues(alpha: .08)),
          alignment: Alignment.center,
          child: Text('×', style: TextStyle(fontSize: 18, color: tokens.fg)),
        ),
      ),
    );
  }
}

class _SelectedCard extends StatelessWidget {
  const _SelectedCard({super.key, required this.memory, required this.onOpen, required this.onClose});

  final Memory memory;
  final VoidCallback onOpen;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    final meta = [
      if (memory.placeName != null) memory.placeName!,
      memory.photoCount == 0 ? 'note only' : (memory.photoCount == 1 ? '1 photo' : '${memory.photoCount} photos'),
    ].join(' · ');
    return Rise(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: tokens.day ? const Color(0xEBFFFFFF) : const Color(0xEB0D161E),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: tokens.accent.withValues(alpha: .35)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                width: 88,
                height: 88,
                child: memory.coverImage == null
                    ? ColoredBox(color: tokens.accent.withValues(alpha: .12), child: Center(child: Text('✦', style: TextStyle(color: tokens.accent, fontSize: 22))))
                    : AppImage(memory.coverImage!, width: 88, height: 88),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(AppDateFormat.fullDate(memory.memoryDate).toUpperCase(),
                      style: Sky.label(color: tokens.accent).copyWith(fontSize: 11, letterSpacing: 11 * .14)),
                  const SizedBox(height: 4),
                  Text(memory.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: Sky.heading(size: 20, color: tokens.fg, height: 1.1).copyWith(letterSpacing: -.4)),
                  const SizedBox(height: 4),
                  Text(meta, style: Sky.body2(size: 12, color: tokens.muted)),
                  const SizedBox(height: 8),
                  SkyButton(label: 'Open', height: 34, expand: false, onPressed: onOpen),
                ],
              ),
            ),
            const SizedBox(width: 8),
            _RoundClose(onTap: onClose, tooltip: 'Close', size: 40),
          ],
        ),
      ),
    );
  }
}

/// "✦ A star from 3 years ago".
class _OnThisDayCard extends StatelessWidget {
  const _OnThisDayCard({required this.memory, required this.onTap});

  final Memory memory;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    final years = DateTime.now().year - memory.memoryDate.year;
    final kicker = years <= 0 ? '✦ ON THIS DAY' : '✦ A STAR FROM $years ${years == 1 ? 'YEAR' : 'YEARS'} AGO';
    return Rise(
      delay: const Duration(milliseconds: 400),
      child: GlassCard(
        onTap: onTap,
        padding: const EdgeInsets.all(12),
        radius: 18,
        color: tokens.accent.withValues(alpha: .08),
        child: Row(
          children: [
            if (memory.coverImage != null) ...[
              SizedBox(width: 64, height: 64, child: AppImage(memory.coverImage!, width: 64, height: 64, semanticLabel: memory.title)),
              const SizedBox(width: 14),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(kicker, style: Sky.label(color: tokens.accent).copyWith(fontSize: 11, letterSpacing: 11 * .14)),
                  const SizedBox(height: 3),
                  Text(memory.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Sky.heading(size: 18, color: tokens.fg, height: 1.15).copyWith(fontWeight: FontWeight.w700, letterSpacing: -.3)),
                  const SizedBox(height: 3),
                  Text(
                    [AppDateFormat.shortDate(memory.memoryDate), if (memory.placeName != null) memory.placeName!].join(' · '),
                    style: Sky.body2(size: 12, color: tokens.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "⟷ Then & now · 3 years apart": the oldest and newest photo at a place,
/// found by the app (ThenNowPair). Opens the Then & Now screen.
class _ThenNowCard extends StatelessWidget {
  const _ThenNowCard({required this.thenNow, required this.onTap});

  final HomeThenNow thenNow;
  final VoidCallback onTap;

  static const _sepia = ColorFilter.matrix([
    .70, .45, .11, 0, 0, //
    .27, .73, .10, 0, 0, //
    .21, .40, .52, 0, 0, //
    0, 0, 0, 1, 0,
  ]);

  String get _apart {
    final pair = thenNow.pair;
    final years = AppDateFormat.yearsAgo(pair.then.date, pair.now.date);
    if (years >= 1) return years == 1 ? '1 YEAR APART' : '$years YEARS APART';
    final months = (pair.now.date.year - pair.then.date.year) * 12 + pair.now.date.month - pair.then.date.month;
    if (months >= 2) return '$months MONTHS APART';
    final days = pair.gap.inDays;
    if (days >= 14) return '${(days / 7).round()} WEEKS APART';
    return days <= 1 ? '1 DAY APART' : '$days DAYS APART';
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    final pair = thenNow.pair;
    Widget thumb(String url, {bool sepia = false}) {
      final image = AppImage(url, width: 44, height: 64);
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(width: 44, height: 64, child: sepia ? ColorFiltered(colorFilter: _sepia, child: image) : image),
      );
    }

    return Rise(
      delay: const Duration(milliseconds: 400),
      child: GlassCard(
        onTap: onTap,
        padding: const EdgeInsets.all(12),
        radius: 18,
        color: tokens.accent.withValues(alpha: .08),
        child: Row(
          children: [
            thumb(pair.then.url, sepia: true),
            const SizedBox(width: 4),
            thumb(pair.now.url),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('⟷ THEN & NOW · $_apart', style: Sky.label(color: tokens.accent).copyWith(fontSize: 11, letterSpacing: 11 * .14)),
                  const SizedBox(height: 3),
                  Text(
                    'Same spot, ${thenNow.placeName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Sky.heading(size: 18, color: tokens.fg, height: 1.15).copyWith(fontWeight: FontWeight.w700, letterSpacing: -.3),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${AppDateFormat.shortMonthYear(pair.then.date)} → ${AppDateFormat.shortMonthYear(pair.now.date)}',
                    style: Sky.body2(size: 12, color: tokens.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Round search button (top right): a [GhostButton.round] with the drawn
/// search icon, since the fonts have no magnifier glyph.
class _SearchButton extends StatelessWidget {
  const _SearchButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return Tooltip(
      message: 'Search your memories',
      child: Semantics(
        button: true,
        label: 'Search your memories',
        excludeSemantics: true,
        child: GestureDetector(
          onTap: onPressed,
          child: Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: tokens.day ? const Color(0x99FFFFFF) : const Color(0x59060914),
              shape: BoxShape.circle,
              border: Border.all(color: tokens.day ? tokens.fieldBorder : const Color(0x596EF0C2)),
            ),
            child: SkyIconView(SkyIcon.search, color: tokens.fg, size: 20),
          ),
        ),
      ),
    );
  }
}
