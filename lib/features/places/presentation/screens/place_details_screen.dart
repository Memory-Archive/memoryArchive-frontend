import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/helpers/date_format.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/sky/ghost_finger.dart';
import '../../../../core/sky/sky_images.dart';
import '../../../../core/sky/sky_page.dart';
import '../../../../core/sky/sky_scene.dart';
import '../../../../core/sky/sky_theme.dart';
import '../../../../core/sky/sky_widgets.dart';
import '../../../memories/domain/entities/memory.dart';
import '../../../memories/domain/repositories/memories_repository.dart';
import '../../domain/entities/place.dart';
import '../../domain/entities/then_now_pair.dart';
import '../../domain/repositories/places_repository.dart';
import '../cubit/place_cover_cubit.dart';
import '../cubit/place_details_cubit.dart';
import '../widgets/place_cover.dart';

/// Place details: the place's memories are an elastic constellation. Drag a
/// star and the links stretch and spring back; tap one to bloom its photo
/// and open it. "Scrub through time" lights the stars in the order the
/// memories happened; "▶ Replay your story" plays it.
class PlaceDetailsScreen extends StatelessWidget {
  const PlaceDetailsScreen({super.key, required this.placeId});

  /// The saved place's id (`saved_places.id`).
  final String placeId;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => PlaceDetailsCubit(getIt<PlacesRepository>(), getIt<MemoriesRepository>(), placeId)..load()),
        BlocProvider(create: (_) => PlaceCoverCubit(getIt<PlacesRepository>(), placeId)),
      ],
      child: BlocListener<PlaceCoverCubit, PlaceCoverState>(
        // A new cover shows on this screen straight away; the Places list
        // and Favourites reload when the user goes back to them.
        listenWhen: (a, b) =>
            a.status != b.status && (b.status == CoverUploadStatus.success || b.status == CoverUploadStatus.removed),
        listener: (context, cover) {
          final updated = cover.savedPlace;
          if (updated != null) context.read<PlaceDetailsCubit>().coverUpdated(updated);
        },
        child: BlocConsumer<PlaceDetailsCubit, PlaceDetailsState>(
          listener: (context, state) {
            if (state is PlaceDetailsLoaded) {
              if (state.message != null) showSkyToast(context, state.message!);
              if (state.removed) context.go(AppRoutes.places);
            }
          },
          builder: (context, state) => switch (state) {
            PlaceDetailsLoading() => SkyPage(child: const Center(child: SkyLoader())),
            PlaceDetailsFailure(:final error) => SkyPage(
                child: Padding(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SkyTopBar(fallbackRoute: AppRoutes.places),
                      const Spacer(),
                      error.isNotImplemented
                          ? const SkyMessage(title: 'Coming soon', message: "Place details will open once the server's saved places are ready.")
                          : SkyMessage(
                              title: "This place didn't load",
                              message: error.message,
                              action: 'Try again',
                              onAction: () => context.read<PlaceDetailsCubit>().load(),
                            ),
                      const Spacer(),
                    ],
                  ),
                ),
              ),
            PlaceDetailsLoaded loaded => _Details(state: loaded),
          },
        ),
      ),
    );
  }
}

class _Node {
  _Node(this.memory, this.home, this.r, this.ph, this.time) : pos = home;

  final Memory memory;
  final Offset home; // design frame
  final double r;
  final double ph;
  final double time; // 0..1000
  Offset pos; // design frame
  Offset v = Offset.zero;
  double lit = 1, flash = 0;
}

class _Details extends StatefulWidget {
  const _Details({required this.state});

  final PlaceDetailsLoaded state;

  @override
  State<_Details> createState() => _DetailsState();
}

class _DetailsState extends State<_Details> {
  final _sky = SkyController();
  final _images = SkyImages();
  List<_Node> _nodes = [];
  List<(int, int)> _links = [];
  List<double> _rest = [];
  String _ids = '';
  int _grab = -1, _sel = -1;
  double _selT = 0, _moved = 0;
  DateTime _t0 = DateTime.now();
  Offset? _ptr;
  double _time = 1000, _timeTarget = 1000;
  bool _playing = false;
  int _shown = 0;

  @override
  void initState() {
    super.initState();
    _build();
    _sky.hints([
      GhostHint(GhostKind.drag, [
        () => _nodes.length < 2 ? null : _sky.at(_nodes[1].home.dx, _nodes[1].home.dy),
        () => _nodes.length < 2 ? null : _sky.at(_nodes[1].home.dx + (_nodes[1].home.dx > 195 ? -80 : 80), _nodes[1].home.dy + 60),
      ], label: 'stretch'),
      GhostHint(GhostKind.tap, [() => _nodes.isEmpty ? null : _sky.at(_nodes.last.pos.dx, _nodes.last.pos.dy)], label: 'open'),
    ], max: 5);
  }

  @override
  void didUpdateWidget(covariant _Details old) {
    super.didUpdateWidget(old);
    _build();
  }

  @override
  void dispose() {
    _images.dispose();
    _sky.dispose();
    super.dispose();
  }

  /// Lays the memories out as a constellation, oldest first, with springs
  /// between neighbours in time and a few across.
  void _build() {
    final memories = [...widget.state.memories]..sort((a, b) => a.memoryDate.compareTo(b.memoryDate));
    final ids = memories.map((m) => m.id).join(',');
    if (ids == _ids) {
      for (final n in _nodes) {
        final m = memories.firstWhere((x) => x.id == n.memory.id, orElse: () => n.memory);
        if (!identical(m, n.memory)) _nodes[_nodes.indexOf(n)] = _Node(m, n.home, n.r, n.ph, n.time)..pos = n.pos;
      }
      return;
    }
    _ids = ids;
    _sel = -1;
    final rnd = math.Random(widget.state.savedPlace.id.hashCode);
    final n = memories.length;
    if (n == 0) {
      _nodes = [];
      _links = [];
      _rest = [];
      return;
    }
    final first = memories.first.memoryDate.millisecondsSinceEpoch.toDouble();
    final last = memories.last.memoryDate.millisecondsSinceEpoch.toDouble();
    final span = math.max(1.0, last - first);
    final cols = n <= 4 ? 2 : (n <= 12 ? 3 : 4);
    final rows = (n / cols).ceil();
    _nodes = [
      for (var i = 0; i < n; i++)
        _Node(
          memories[i],
          Offset(
            70 + ((i % cols) + (((i ~/ cols).isOdd) ? .5 : 0)) * (250 / math.max(1, cols - .5)) + (rnd.nextDouble() - .5) * 40,
            230 + (i ~/ cols) * (330 / math.max(1, rows)) + (rnd.nextDouble() - .5) * 40,
          ),
          2 + math.min(2.4, memories[i].photoCount * .4) + (memories[i].isFavourite ? .6 : 0),
          rnd.nextDouble() * 6.3,
          n == 1 ? 0 : (memories[i].memoryDate.millisecondsSinceEpoch - first) / span * 1000,
        ),
    ];
    _links = [for (var i = 1; i < n; i++) (i - 1, i)];
    for (var i = 0; i + cols < n; i += 2) {
      _links.add((i, i + cols));
    }
    _rest = [for (final (a, b) in _links) (_nodes[a].home - _nodes[b].home).distance];
  }

  int _nearest(Offset design) {
    var best = -1;
    var bd = 40.0;
    for (var i = 0; i < _nodes.length; i++) {
      final n = _nodes[i];
      if (n.lit < .5) continue;
      final d = (n.pos - design).distance;
      if (d < bd) {
        bd = d;
        best = i;
      }
    }
    return best;
  }

  Offset _toDesign(Offset p) => Offset(p.dx / _sky.ax(1), p.dy / _sky.ay(1));

  void _down(PointerDownEvent e) {
    final p = _toDesign(e.position);
    _grab = _nearest(p);
    _moved = 0;
    _t0 = DateTime.now();
    _ptr = p;
  }

  void _move(PointerMoveEvent e) {
    final p = _toDesign(e.position);
    final last = _ptr ?? p;
    _moved += (p.dx - last.dx).abs() + (p.dy - last.dy).abs();
    _ptr = p;
    if (_grab >= 0) {
      final n = _nodes[_grab];
      n.v = (p - n.pos) * .5;
      n.pos = p;
    }
  }

  void _up(PointerEvent e) {
    final quick = DateTime.now().difference(_t0).inMilliseconds < 400;
    if (_grab >= 0 && _moved < 8 && quick) {
      _sel = _sel == _grab ? -1 : _grab;
      _selT = 0;
      final n = _nodes[_grab];
      _sky.burst(_sky.at(n.pos.dx, n.pos.dy), 18, speed: 3);
      HapticFeedback.selectionClick();
      setState(() {});
    } else if (_grab < 0 && _moved < 8 && _sel >= 0) {
      setState(() => _sel = -1);
    }
    _grab = -1;
    _ptr = null;
  }

  void _paint(Canvas canvas, Size size, SkyController sky) {
    final dt = sky.dt, t = sky.t;
    final day = sky.day > .5;
    Offset at(Offset d) => sky.at(d.dx, d.dy);

    if (_playing) {
      _time = math.min(1000, _time + 4 * dt);
      _timeTarget = _time;
      if (_time >= 1000) {
        _playing = false;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) setState(() {});
        });
      }
    } else {
      _time += (_timeTarget - _time) * .25;
    }
    var shown = 0;
    for (final n in _nodes) {
      final on = _time >= n.time - .5;
      if (on && n.lit < .5) {
        n.flash = 1;
        sky.burst(at(n.pos), 22, speed: 3);
        HapticFeedback.selectionClick();
      }
      n.lit += ((on ? 1 : 0) - n.lit) * .15;
      if (on) shown++;
      n.flash = math.max(0, n.flash - .03 * dt);
    }
    if (shown != _shown || _playing) {
      _shown = shown;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    }

    // Springs.
    for (var it = 0; it < 2; it++) {
      for (var i = 0; i < _links.length; i++) {
        final (a, b) = _links[i];
        final A = _nodes[a], B = _nodes[b];
        final d = B.pos - A.pos;
        final len = math.max(1.0, d.distance);
        final f = (len - _rest[i]) * .02;
        final fv = d / len * f;
        if (a != _grab) A.v += fv;
        if (b != _grab) B.v -= fv;
      }
    }
    final ptr = _ptr;
    for (var i = 0; i < _nodes.length; i++) {
      if (i == _grab) continue;
      final n = _nodes[i];
      n.v += Offset((n.home.dx - n.pos.dx) * .012 + math.sin(t * .8 + n.ph) * .02, (n.home.dy - n.pos.dy) * .012 + math.cos(t * .7 + n.ph) * .02);
      if (ptr != null && _grab < 0) {
        final d = n.pos - ptr;
        final dist = d.distance;
        if (dist < 70 && dist > 0) n.v += d / dist * (1 - dist / 70) * .9;
      }
      n.v *= .9;
      n.pos += n.v * dt;
    }

    final dim = _sel >= 0 ? .25 : 1.0;
    final accent = day ? Sky.dayStar : Sky.mint;
    final bright = day ? Sky.dayAccent : Sky.softer;
    for (var i = 0; i < _links.length; i++) {
      final (a, b) = _links[i];
      final A = _nodes[a], B = _nodes[b];
      final l = math.min(A.lit, B.lit);
      if (l < .02) continue;
      final stretch = math.min(1.0, ((B.pos - A.pos).distance - _rest[i]).abs() / 60);
      final alpha = (.3 + stretch * .6) * l * (_sel >= 0 && (a == _sel || b == _sel) ? 1 : dim);
      canvas.drawLine(
          at(A.pos),
          at(A.pos + (B.pos - A.pos) * l),
          Paint()
            ..strokeWidth = 1 + stretch * 1.5
            ..color = (stretch > .2 ? bright : accent).withValues(alpha: alpha.clamp(0.0, 1.0)));
    }
    for (var i = 0; i < _nodes.length; i++) {
      final n = _nodes[i];
      if (n.lit < .02) continue;
      final a = (i == _sel ? 1 : dim) * n.lit * (.8 + .2 * math.sin(t * 2 + n.ph));
      final p = at(n.pos);
      drawStar(canvas, p.dx, p.dy, n.r * (1 + n.flash * 3) * (i == _grab ? 1.5 : 1), a,
          day: sky.day, sprite: n.memory.isFavourite ? StarSprite.gold : null);
    }
    if (_sel >= 0 && _sel < _nodes.length) {
      _selT = math.min(1, _selT + .06 * dt);
      final k = 1 - math.pow(1 - _selT, 3).toDouble();
      final n = _nodes[_sel];
      final from = at(n.pos);
      final to = sky.at(195, 360);
      final p = Offset.lerp(from, to, k)!;
      final s = (20 + k * 130) * sky.s;
      canvas.drawLine(from, p, Paint()..color = bright.withValues(alpha: .6 * k));
      drawStar(canvas, p.dx, p.dy, 8 + k * 14, .5 * k, day: sky.day);
      final img = _images.image(n.memory.coverImage);
      final rect = Rect.fromCenter(center: p, width: s, height: s);
      if (img != null) {
        drawCover(canvas, img, rect, paint: Paint()..color = Color.fromRGBO(255, 255, 255, k));
      } else {
        canvas.drawRect(rect, Paint()..color = (day ? Sky.dayBgGlow : Sky.bgGlow).withValues(alpha: k));
        drawSkyText(canvas, '✦', p + Offset(0, s * .12), Sky.body2(size: s * .3, color: accent), alpha: k);
      }
      canvas.drawRect(
          rect,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = accent.withValues(alpha: k));
    }
    if (_grab >= 0) {
      final p = at(_nodes[_grab].pos);
      drawSkyText(canvas, 'stretch me', p - const Offset(0, 18), Sky.body2(size: 11, weight: FontWeight.w600, color: day ? Sky.dayText : Sky.text),
          alpha: .9);
    }
  }

  String _when(double time) {
    if (_nodes.isEmpty || time >= 999) return 'today';
    final first = _nodes.first.memory.memoryDate.millisecondsSinceEpoch;
    final last = _nodes.last.memory.memoryDate.millisecondsSinceEpoch;
    return AppDateFormat.shortMonthYear(DateTime.fromMillisecondsSinceEpoch(first + ((last - first) * time / 1000).round()));
  }

  Future<void> _openMemory(Memory m) async {
    await context.push(AppRoutes.memoryDetailsPath(m.id));
    if (mounted) context.read<PlaceDetailsCubit>().load();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final saved = state.savedPlace;
    final place = saved.place;
    final cubit = context.read<PlaceDetailsCubit>();
    final tokens = SkyTokens.of(context);
    final total = state.memoryCount ?? _nodes.length;
    final sel = _sel >= 0 && _sel < _nodes.length ? _nodes[_sel].memory : null;
    final panel = tokens.day ? const Color(0xEBFFFFFF) : const Color(0xD90D161E);
    final firstDate = _nodes.isEmpty ? null : _nodes.first.memory.memoryDate;
    final lastDate = _nodes.isEmpty ? null : _nodes.last.memory.memoryDate;
    // Then & Now is only offered when the app can make one by itself: photos
    // here from at least two memories on different days (ThenNowPair).
    final hasThenNow = ThenNowPair.find(state.memories, placeId: place.id) != null;

    final subtitle = switch ((state.memoryCount, _nodes.length)) {
      (null, 0) => 'Memories will show here once the server sends them.',
      (_, 0) => saved.status == PlaceStatus.planned ? 'On your wish list · no memories yet' : 'No memories here yet',
      _ => null,
    };

    return SkyPage(
      controller: _sky,
      layers: [_paint],
      child: Stack(
        children: [
          Positioned.fill(
            child: Semantics(
              label: "${place.name}'s memories as an elastic constellation. Drag stars, tap one to open it.",
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: _down,
                onPointerMove: _move,
                onPointerUp: _up,
                onPointerCancel: _up,
              ),
            ),
          ),
          Positioned(
            left: 22,
            right: 22,
            top: 18,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    GhostButton.round(
                      symbol: '←',
                      tooltip: 'Back to places',
                      onPressed: () => context.canPop() ? context.pop() : context.go(AppRoutes.places),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        (place.address ?? saved.status.label).toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Sky.label(color: tokens.muted).copyWith(letterSpacing: 12 * .16),
                      ),
                    ),
                    GhostButton.round(
                      symbol: '✦',
                      tooltip: saved.isFavourite ? 'Remove from favourites' : 'Add to favourites',
                      color: saved.isFavourite ? Sky.goldSoft : tokens.muted,
                      borderColor: saved.isFavourite ? Sky.goldSoft : null,
                      glow: saved.isFavourite ? Sky.gold : null,
                      onPressed: cubit.toggleFavourite,
                    ),
                    const SizedBox(width: 8),
                    GhostButton(
                      label: 'Edit',
                      height: 40,
                      onPressed: () async {
                        final changed = await context.push<bool>(AppRoutes.editPlacePath(saved.id));
                        if (changed == true) cubit.load();
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                // Full width, as before covers: a long word must not break.
                Text(place.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: Sky.heading(size: 48, color: tokens.fg, height: .95)),
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (subtitle != null)
                            Text(subtitle, style: Sky.body2(size: 13, color: tokens.muted))
                          else
                            Text.rich(
                              TextSpan(children: [
                                TextSpan(text: '$_shown', style: TextStyle(color: tokens.accent)),
                                TextSpan(text: ' of $total ${total == 1 ? 'star' : 'stars'} lit · ${_when(_time)}'),
                              ]),
                              style: Sky.body2(size: 13, color: tokens.muted),
                            ),
                          if (saved.notes != null && saved.notes!.trim().isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(saved.notes!, maxLines: 2, overflow: TextOverflow.ellipsis, style: Sky.body2(size: 13, color: tokens.body)),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    PlaceCoverTile(coverUrl: saved.coverUrl, size: 72),
                  ],
                ),
                const PlaceCoverStatus(),
              ],
            ),
          ),
          if (sel != null)
            Positioned(
              left: 16,
              right: 16,
              bottom: 214,
              child: Rise(
                key: ValueKey(sel.id),
                child: GlassCard(
                  radius: 20,
                  color: panel,
                  padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(AppDateFormat.fullDate(sel.memoryDate).toUpperCase(),
                                style: Sky.label(color: tokens.accent, size: 11).copyWith(letterSpacing: 11 * .14)),
                            const SizedBox(height: 4),
                            Text(sel.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Sky.heading(size: 22, color: tokens.fg)),
                            const SizedBox(height: 2),
                            Text(
                              sel.photoCount == 0 ? 'Note only' : '${sel.photoCount} ${sel.photoCount == 1 ? 'photo' : 'photos'}',
                              style: Sky.body2(size: 12, color: tokens.muted),
                            ),
                          ],
                        ),
                      ),
                      SkyButton(label: 'Open', expand: false, height: 34, onPressed: () => _openMemory(sel)),
                    ],
                  ),
                ),
              ),
            ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 24,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: GhostButton(
                        label: '+ Memory here',
                        expand: true,
                        onPressed: () => context.push(AppRoutes.createMemoryAtPlacePath(place.id, place.name)),
                      ),
                    ),
                    if (hasThenNow) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: GhostButton(
                          label: '⟷ Then & now',
                          expand: true,
                          onPressed: () => context.push(AppRoutes.thenNowPath(saved.id)),
                        ),
                      ),
                    ],
                  ],
                ),
                if (_nodes.length > 1) ...[
                  const SizedBox(height: 10),
                  GlassCard(
                    radius: 22,
                    color: panel,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(child: Text('SCRUB THROUGH TIME', style: Sky.label(color: tokens.muted, size: 11).copyWith(letterSpacing: 11 * .14))),
                            SkyButton(
                              label: _playing ? 'Pause' : '▶ Replay your story',
                              expand: false,
                              height: 32,
                              onPressed: () => setState(() {
                                _playing = !_playing;
                                if (_playing && _time >= 999) _time = 0;
                              }),
                            ),
                          ],
                        ),
                        SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            activeTrackColor: tokens.accent,
                            inactiveTrackColor: tokens.accent.withValues(alpha: .2),
                            thumbColor: tokens.accent,
                            overlayColor: tokens.accent.withValues(alpha: .15),
                            trackHeight: 3,
                          ),
                          child: Slider(
                            value: (_playing ? _time : _timeTarget).clamp(0, 1000),
                            max: 1000,
                            label: _when(_timeTarget),
                            semanticFormatterCallback: (v) => _when(v),
                            onChanged: (v) => setState(() {
                              _playing = false;
                              _timeTarget = v;
                            }),
                          ),
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(AppDateFormat.shortMonthYear(firstDate!), style: Sky.body2(size: 11, color: tokens.muted)),
                            Text(AppDateFormat.shortMonthYear(lastDate!), style: Sky.body2(size: 11, color: tokens.muted)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
