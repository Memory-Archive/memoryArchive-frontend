import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/networking/media_url.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/sky/ghost_finger.dart';
import '../../../../core/sky/sky_images.dart';
import '../../../../core/sky/sky_page.dart';
import '../../../../core/sky/sky_scene.dart';
import '../../../../core/sky/sky_theme.dart';
import '../../../../core/sky/sky_widgets.dart';
import '../../../../core/widgets/app_bottom_nav.dart';
import '../../../ai_recommendations/domain/repositories/ai_recommendations_repository.dart';
import '../../../ai_recommendations/presentation/cubit/suggestions_cubit.dart';
import '../../../ai_recommendations/presentation/widgets/stars_to_light_next.dart';
import '../../domain/entities/place.dart';
import '../../domain/repositories/places_repository.dart';
import '../cubit/places_cubit.dart';

/// Places tab: each saved place is a constellation on a carousel. Swipe
/// sideways to move between them; tap the one in front to enter it. Places
/// on the wish list are dim seed stars in a dashed ring. Search jumps to
/// the first match; All / Visited / Want to go filter the carousel.
/// "✦ For you" shows "Stars to light next": places the AI picked
/// (`GET /recommendations`), loaded the first time the chip is tapped.
class PlacesScreen extends StatelessWidget {
  const PlacesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => PlacesCubit(getIt<PlacesRepository>())..load()),
        BlocProvider(create: (_) => SuggestionsCubit(getIt<AiRecommendationsRepository>())..load()),
      ],
      child: const _PlacesView(),
    );
  }
}

class _Cl {
  _Cl(this.place, math.Random rnd) {
    final m = place.status == PlaceStatus.planned ? 5 : 9 + rnd.nextInt(5);
    for (var j = 0; j < m; j++) {
      final a = j / m * 6.28 + rnd.nextDouble() * .6, r = 30 + rnd.nextDouble() * 60;
      pts.add((Offset(math.cos(a) * r, math.sin(a) * r * .8), rnd.nextDouble() * 6));
    }
  }

  final SavedPlace place;
  final List<(Offset, double)> pts = [];
  double hl = 0;

  bool get want => place.status == PlaceStatus.planned;
}

class _PlacesView extends StatefulWidget {
  const _PlacesView();

  @override
  State<_PlacesView> createState() => _PlacesViewState();
}

class _PlacesViewState extends State<_PlacesView> {
  final _sky = SkyController();
  final _images = SkyImages();
  final Map<String, _Cl> _cache = {};
  List<_Cl> _list = [];
  double _pos = 0, _vp = 0;
  double? _dragX;
  double _moved = 0;
  int? _target;
  int _cur = -1;
  String _query = '';

  /// "✦ For you" is on: the picks row replaces the place's name and button.
  bool _forYou = false;

  static const double _cy = 400;

  @override
  void initState() {
    super.initState();
    _sky.hints([
      GhostHint(GhostKind.drag, [() => _sky.at(300, _cy), () => _sky.at(90, _cy)], label: 'swipe', when: () => _list.length > 1),
    ], max: 3);
  }

  @override
  void dispose() {
    _images.dispose();
    _sky.dispose();
    super.dispose();
  }

  void _sync(List<SavedPlace> visible) {
    final ids = visible.map((p) => p.id).join(',');
    if (ids == _list.map((c) => c.place.id).join(',')) {
      // Same places: pick up changes (status, favourite) in place.
      for (var i = 0; i < visible.length; i++) {
        final c = _list[i];
        if (!identical(c.place, visible[i])) _list[i] = _cache[visible[i].id] = _Cl(visible[i], math.Random(visible[i].id.hashCode))..hl = c.hl;
      }
      return;
    }
    _list = [for (final p in visible) _cache[p.id] ??= _Cl(p, math.Random(p.id.hashCode))];
    _pos = 0;
    _cur = -1;
  }

  int get _front => _list.isEmpty ? -1 : _pos.round().clamp(0, _list.length - 1);

  void _search(String q) {
    _query = q.trim().toLowerCase();
    final i = _list.indexWhere((c) => _query.isNotEmpty && c.place.name.toLowerCase().startsWith(_query));
    final j = i >= 0 ? i : _list.indexWhere((c) => _query.isNotEmpty && c.place.name.toLowerCase().contains(_query));
    if (j >= 0) {
      _vp = 0;
      _target = j;
    }
  }

  Future<void> _open(BuildContext context, _Cl c) async {
    final cubit = context.read<PlacesCubit>();
    if (c.want) {
      await context.push<bool>(AppRoutes.editPlacePath(c.place.id));
    } else {
      await context.push(AppRoutes.placeDetailsPath(c.place.id));
    }
    if (mounted) cubit.load();
  }

  void _paint(Canvas canvas, Size size, SkyController sky) {
    final dt = sky.dt, t = sky.t, u = sky.s;
    final day = sky.day > .5;
    if (_list.isEmpty) return;
    if (_dragX == null) {
      if (_target != null) {
        _pos += (_target! - _pos) * .1 * dt;
        if ((_target! - _pos).abs() < .01) _target = null;
      } else {
        _pos += _vp * dt;
        _vp *= math.pow(.9, dt).toDouble();
        if (_vp.abs() < .01) _pos += (_pos.roundToDouble() - _pos) * .12 * dt;
      }
    }
    _pos = _pos.clamp(-.4, _list.length - .6);
    final f = _front;
    if (f != _cur) {
      _cur = f;
      HapticFeedback.selectionClick();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    }
    final line = (day ? Sky.dayStar : Sky.soft);
    for (var i = 0; i < _list.length; i++) {
      final c = _list[i];
      final off = i - _pos;
      final x = size.width / 2 + off * 250 * u;
      final y = sky.at(0, _cy).dy + off.abs() * 30 * u;
      final s = (1 - math.min(.5, off.abs() * .35)) * u;
      final a = math.max(0.0, 1 - off.abs() * .6);
      if (a <= 0) continue;
      final hit = _query.isNotEmpty && c.place.name.toLowerCase().contains(_query);
      c.hl += ((hit ? 1 : 0) - c.hl) * .1 * dt;
      final sp = t * (c.want ? .1 : .25) * (i.isOdd ? 1 : -1);
      final cs = math.cos(sp), sn = math.sin(sp);
      final pts = [
        for (final (p, _) in c.pts) Offset(x + (p.dx * cs - p.dy * sn) * s, y + (p.dx * sn + p.dy * cs) * s * .8),
      ];
      if (!c.want) {
        final paint = Paint()..color = line.withValues(alpha: a * (.3 + c.hl * .5));
        for (var j = 1; j < pts.length; j++) {
          canvas.drawLine(pts[j - 1], pts[j], paint);
        }
      } else {
        final ring = Paint()
          ..style = PaintingStyle.stroke
          ..color = line.withValues(alpha: a * .4);
        final r = 70 * s;
        final n = (2 * math.pi * r / 9).floor();
        for (var k = 0; k < n; k++) {
          canvas.drawArc(Rect.fromCircle(center: Offset(x, y), radius: r), k * 9 / r, 3 / r, false, ring);
        }
      }
      // The place's cover photo (DAW-144), a round window in the middle of
      // its constellation. No cover: just the stars.
      final cover = _images.image(resolveMediaUrl(c.place.coverUrl));
      if (cover != null) {
        final circle = Rect.fromCircle(center: Offset(x, y), radius: 34 * s);
        canvas.drawCircle(
            circle.center,
            circle.width / 2 + 4,
            Paint()
              ..color = line.withValues(alpha: a * .35)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10));
        canvas.save();
        canvas.clipPath(Path()..addOval(circle));
        drawCover(canvas, cover, circle, paint: Paint()..color = Color.fromRGBO(255, 255, 255, a));
        canvas.restore();
        canvas.drawCircle(
            circle.center,
            circle.width / 2,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.5
              ..color = line.withValues(alpha: a * .8));
      }
      for (var j = 0; j < pts.length; j++) {
        final base = c.want ? .9 : (c.place.isFavourite ? 2.6 : 2.0);
        drawStar(canvas, pts[j].dx, pts[j].dy, base * s / u + math.sin(t * 2 + c.pts[j].$2) * .3 + c.hl * 1.5, a * (c.want ? .45 : .9),
            day: sky.day, sprite: c.place.isFavourite && j == 0 ? StarSprite.gold : null);
      }
      if (off.abs() > .5) {
        drawSkyText(canvas, c.place.name, Offset(x, y + 120 * s), Sky.heading(size: 20 * s, color: day ? Sky.dayMuted : Sky.body, height: 1), alpha: a * .7);
      }
    }
  }

  String _meta(SavedPlace p) {
    if (p.status == PlaceStatus.planned) {
      return 'A seed star · ${p.place.address ?? 'on your wish list'}';
    }
    return [p.place.address ?? 'Visited', if (p.isFavourite) '✦ favourite'].join(' · ');
  }

  static String _label(PlacesFilter f) => switch (f) {
        PlacesFilter.all => 'All',
        PlacesFilter.visited => 'Visited',
        PlacesFilter.planned => 'Want to go',
      };

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    final h = MediaQuery.sizeOf(context).height;
    final top = MediaQuery.paddingOf(context).top;
    return BlocBuilder<PlacesCubit, PlacesState>(
      builder: (context, state) {
        final cubit = context.read<PlacesCubit>();
        if (state.status == PlacesStatus.loaded) _sync(state.visible);
        final f = _front;
        final current = f >= 0 ? _list[f] : null;
        return SkyPage(
          controller: _sky,
          layers: [_paint],
          tab: AppTab.places,
          child: Stack(
            children: [
              Positioned.fill(
                child: Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (e) {
                    _dragX = e.position.dx;
                    _moved = 0;
                    _vp = 0;
                    _target = null;
                  },
                  onPointerMove: (e) {
                    final x = _dragX;
                    if (x == null) return;
                    _moved += (e.position.dx - x).abs();
                    _vp = -(e.position.dx - x) / (200 * _sky.s);
                    _pos += _vp;
                    _dragX = e.position.dx;
                  },
                  onPointerUp: (e) {
                    if (_moved < 6 && _dragX != null && current != null) {
                      final p = e.position;
                      final cy = _sky.at(0, _cy).dy;
                      if ((p.dy - cy).abs() < 110 * _sky.s) {
                        _sky.burst(p, 20, speed: 3);
                        if ((p.dx - MediaQuery.sizeOf(context).width / 2).abs() < 100 * _sky.s) {
                          Future<void>.delayed(const Duration(milliseconds: 350), () {
                            if (mounted) _open(this.context, current);
                          });
                        }
                      }
                    }
                    _dragX = null;
                  },
                  onPointerCancel: (_) => _dragX = null,
                ),
              ),
              Positioned(
                left: 22,
                right: 22,
                top: 22,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                state.status == PlacesStatus.loaded
                                    ? '${state.count(PlacesFilter.all)} PLACES · ${state.count(PlacesFilter.planned)} ON YOUR WISH LIST'
                                    : 'YOUR PLACES',
                                style: Sky.label(color: tokens.muted).copyWith(letterSpacing: 12 * .16),
                              ),
                              const SizedBox(height: 6),
                              const SkyHeading(before: 'Your ', accent: 'places', size: 40),
                            ],
                          ),
                        ),
                        GhostButton.round(
                          symbol: '◎',
                          tooltip: 'Show on map',
                          onPressed: () async {
                            await context.push(AppRoutes.placesMap);
                            cubit.load();
                          },
                        ),
                        const SizedBox(width: 8),
                        GhostButton.round(
                          symbol: '+',
                          tooltip: 'Add place',
                          onPressed: () async {
                            final added = await context.push<bool>(AppRoutes.addPlace);
                            if (added == true) cubit.load();
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    SkyField(
                      hint: 'Search a place…',
                      keyboardType: TextInputType.text,
                      textInputAction: TextInputAction.search,
                      onChanged: (q) {
                        _search(q);
                        setState(() {});
                      },
                      autovalidate: false,
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        SkyChip(
                          '✦ For you',
                          selected: _forYou,
                          highlight: true,
                          onTap: () {
                            setState(() => _forYou = !_forYou);
                            _sky.burst(_sky.at(Sky.designWidth / 2, _cy), 30, speed: 4);
                          },
                        ),
                        for (final filter in PlacesFilter.values)
                          SkyChip(
                            state.status == PlacesStatus.loaded ? '${_label(filter)} · ${state.count(filter)}' : _label(filter),
                            selected: !_forYou && state.filter == filter,
                            onTap: () {
                              setState(() => _forYou = false);
                              cubit.setFilter(filter);
                              _sky.burst(_sky.at(Sky.designWidth / 2, _cy), 30, speed: 4);
                            },
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              if (_forYou)
                Positioned(
                  left: 0,
                  right: 0,
                  top: h * 560 / Sky.designHeight - top,
                  child: Rise(
                    child: StarsToLightNext(
                      onSaved: () {
                        cubit.setFilter(PlacesFilter.all);
                        cubit.load();
                      },
                    ),
                  ),
                ),
              if (!_forYou)
              Positioned(
                left: 22,
                right: 22,
                top: h * 590 / Sky.designHeight - top,
                child: switch (state.status) {
                  PlacesStatus.loading => const Center(child: SkyLoader()),
                  PlacesStatus.comingSoon => const SkyMessage(
                      title: 'Coming soon',
                      symbol: '✧',
                      message: "Your list of places will show here once the server's saved places are ready. "
                          'Adding a place already creates it on the server.',
                    ),
                  PlacesStatus.failure => SkyMessage(
                      title: "Your places didn't load",
                      message: state.error?.message ?? AppStrings.genericError,
                      action: 'Try again',
                      onAction: cubit.load,
                    ),
                  PlacesStatus.loaded when current == null => SkyMessage(
                      title: state.places.isEmpty ? 'No places yet' : 'Nothing here',
                      symbol: '✧',
                      message: state.places.isEmpty
                          ? 'Save the spots you love and the ones you still want to see.'
                          : 'No places match this filter.',
                      action: state.places.isEmpty ? 'Add a place' : null,
                      onAction: state.places.isEmpty
                          ? () async {
                              final added = await context.push<bool>(AppRoutes.addPlace);
                              if (added == true) cubit.load();
                            }
                          : null,
                    ),
                  PlacesStatus.loaded => Column(
                      children: [
                        Rise(
                          key: ValueKey(current!.place.id),
                          child: Column(
                            children: [
                              Text(current.place.name,
                                  textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: Sky.heading(size: 34, color: tokens.fg)),
                              const SizedBox(height: 6),
                              Text(_meta(current.place),
                                  textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: Sky.body2(size: 14, color: tokens.muted)),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          width: 220,
                          child: SkyButton(
                            label: current.want ? 'I’ve been here ✦' : 'Enter constellation',
                            onPressed: () => _open(context, current),
                          ),
                        ),
                      ],
                    ),
                },
              ),
            ],
          ),
        );
      },
    );
  }
}
