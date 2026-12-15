import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/helpers/date_format.dart';
import '../../../../core/networking/api_result.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/sky/ghost_finger.dart';
import '../../../../core/sky/sky_images.dart';
import '../../../../core/sky/sky_page.dart';
import '../../../../core/sky/sky_scene.dart';
import '../../../../core/sky/sky_theme.dart';
import '../../../../core/sky/sky_widgets.dart';
import '../../../places/domain/entities/then_now_pair.dart';
import '../../../places/domain/repositories/places_repository.dart';
import '../../domain/entities/memory.dart';
import '../../domain/repositories/memories_repository.dart';
import '../cubit/memory_details_cubit.dart';

/// Memory details: the photos turn on a 3D carousel (drag to spin, it snaps
/// to the nearest photo), dots show which one is in front. ✦ toggles
/// favourite and lights a gold aura; Edit opens Edit memory.
class MemoryDetailsScreen extends StatelessWidget {
  const MemoryDetailsScreen({super.key, required this.memoryId});

  final String memoryId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => MemoryDetailsCubit(getIt<MemoriesRepository>(), memoryId)..load(),
      child: BlocConsumer<MemoryDetailsCubit, MemoryDetailsState>(
        listener: (context, state) {
          if (state is MemoryDetailsLoaded && state.message != null) {
            showSkyToast(context, state.message!);
          }
          if (state is MemoryDetailsDeleted) context.go(AppRoutes.timeline);
        },
        builder: (context, state) => switch (state) {
          MemoryDetailsLoading() || MemoryDetailsDeleted() => SkyPage(child: const Center(child: SkyLoader())),
          MemoryDetailsFailure(:final error) => SkyPage(
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SkyTopBar(fallbackRoute: AppRoutes.timeline),
                    const Spacer(),
                    error.isNotImplemented
                        ? const SkyMessage(
                            title: 'Coming soon',
                            symbol: '✧',
                            message: 'Opening a memory will work as soon as the server can send it.',
                          )
                        : SkyMessage(
                            title: "This memory didn't load",
                            message: error.message,
                            action: 'Try again',
                            onAction: () => context.read<MemoryDetailsCubit>().load(),
                          ),
                    const Spacer(),
                  ],
                ),
              ),
            ),
          MemoryDetailsLoaded(:final memory) => _Details(memory: memory),
        },
      ),
    );
  }
}

class _Details extends StatefulWidget {
  const _Details({required this.memory});

  final Memory memory;

  @override
  State<_Details> createState() => _DetailsState();
}

class _DetailsState extends State<_Details> {
  final _sky = SkyController();
  final _images = SkyImages();
  double _ang = 0, _va = .003;
  double? _dragX;
  double _ign = 0;
  int _front = 0;

  /// True once the place's memories make a Then & Now (two memories with
  /// photos from different days). The card stays hidden until then.
  bool _hasThenNow = false;

  static const double _cy = 245;

  List<String?> get _photos {
    final m = widget.memory;
    final list = m.photos.isNotEmpty ? m.photos : [if (m.coverImage != null) m.coverImage!];
    return list.isEmpty ? [null] : list;
  }

  @override
  void initState() {
    super.initState();
    _ign = widget.memory.isFavourite ? 1 : 0;
    _checkThenNow();
    _sky.hints([
      GhostHint(GhostKind.drag, [() => _sky.at(110, 250), () => _sky.at(290, 250)], label: 'spin', when: () => _photos.length > 1),
    ], max: 3);
  }

  @override
  void didUpdateWidget(covariant _Details old) {
    super.didUpdateWidget(old);
    final fav = widget.memory.isFavourite;
    if (fav != old.memory.isFavourite) _ignite(fav);
  }

  @override
  void dispose() {
    _images.dispose();
    _sky.dispose();
    super.dispose();
  }

  void _ignite(bool on) {
    if (!on) {
      _ign = 0;
      return;
    }
    _ign = 1;
    final c = _sky.at(Sky.designWidth / 2, _cy - 10);
    for (var i = 0; i < 3; i++) {
      Future<void>.delayed(Duration(milliseconds: i * 120), () {
        if (mounted) _sky.burst(c, 50, speed: 6, color: Sky.gold);
      });
    }
    HapticFeedback.mediumImpact();
  }

  void _paint(Canvas canvas, Size size, SkyController sky) {
    final dt = sky.dt;
    final t = sky.t;
    final u = sky.s;
    final day = sky.day > .5;
    final photos = _photos;
    final np = photos.length;
    final cx = size.width / 2;
    final cy = sky.at(0, _cy).dy;
    final step = 6.28318 / np;

    if (_dragX == null) {
      _ang += _va * dt;
      final snap = (_ang / step).round() * step;
      _va *= math.pow(.95, dt).toDouble();
      if (_va.abs() < .004) _ang += (snap - _ang) * .06 * dt;
    }

    if (_ign > 0) {
      final r = (170 + math.sin(t * 2) * 8) * u;
      canvas.drawCircle(
          Offset(cx, cy),
          r,
          Paint()
            ..shader = RadialGradient(colors: const [Color(0x59FFDC82), Color(0x00FFDC82)], stops: const [.12, 1])
                .createShader(Rect.fromCircle(center: Offset(cx, cy), radius: r)));
    }
    canvas.drawOval(
        Rect.fromCenter(center: Offset(cx, cy + 115 * u), width: 260 * u, height: 36 * u),
        Paint()
          ..style = PaintingStyle.stroke
          ..color = (day ? Sky.dayStar : Sky.mint).withValues(alpha: .25));

    final cards = [
      for (var i = 0; i < np; i++)
        (i: i, z: np == 1 ? 1.0 : math.cos(_ang + i * step), x: cx + (np == 1 ? 0 : math.sin(_ang + i * step) * 120 * u)),
    ]..sort((a, b) => a.z.compareTo(b.z));
    for (final q in cards) {
      final s = (.55 + (q.z + 1) * .3) * u;
      final w = 170 * s, h = 210 * s;
      final rect = Rect.fromCenter(center: Offset(q.x, cy), width: w, height: h);
      final rr = RRect.fromRectAndRadius(rect, Radius.circular(18 * s));
      final a = (.35 + (q.z + 1) * .32).clamp(0.0, 1.0);
      canvas.save();
      canvas.clipRRect(rr);
      final img = _images.image(photos[q.i]);
      if (img != null) {
        drawCover(canvas, img, rect, paint: Paint()..color = Color.fromRGBO(255, 255, 255, a));
      } else {
        canvas.drawRect(rect, Paint()..color = (day ? Sky.dayBgGlow : Sky.bgGlow).withValues(alpha: a));
        drawSkyText(canvas, '✦', rect.center + Offset(0, 12 * s), Sky.body2(size: 34 * s, color: day ? Sky.dayStar : Sky.mint), alpha: a);
      }
      canvas.restore();
      if (q.z > .9) {
        canvas.drawRRect(
            rr,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2
              ..color = _ign > 0 ? const Color(0xFFFFE9A8) : (day ? Sky.dayStar : Sky.soft));
      }
      drawStar(canvas, q.x, cy + 115 * u + q.z * 6 * u, 1 + (q.z + 1), .4 + (q.z + 1) * .3, day: sky.day);
    }
    final front = cards.last.i;
    if (front != _front) {
      _front = front;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    }
    if (_ign > 0) {
      for (var i = 0; i < 6; i++) {
        final a = t * .8 + i * 1.047;
        drawStar(canvas, cx + math.cos(a) * 150 * u, cy + math.sin(a) * 40 * u - 120 * u, 1.6, .9, sprite: StarSprite.gold);
      }
    }
  }

  /// Loads the memories at this memory's place to see if they make a Then &
  /// Now, so the card only shows when tapping it would show one.
  Future<void> _checkThenNow() async {
    final placeId = widget.memory.placeId;
    if (placeId == null) return;
    final result = await getIt<MemoriesRepository>().getPage(limit: 50, placeId: placeId);
    if (!mounted) return;
    if (result case ApiSuccess(data: final page)) {
      final has = ThenNowPair.find(page.items, placeId: placeId) != null;
      if (has != _hasThenNow) setState(() => _hasThenNow = has);
    }
  }

  /// A memory knows its place's id, but Place details and Then & now open
  /// by the saved place's id, so find the saved place first.
  Future<void> _openPlace(Memory m, {required bool thenNow}) async {
    final result = await getIt<PlacesRepository>().getSavedPlaces(limit: 100);
    if (!mounted) return;
    switch (result) {
      case ApiSuccess(:final data):
        final saved = data.items.where((p) => p.place.id == m.placeId).firstOrNull;
        if (saved == null) {
          showSkyToast(context, "${m.placeName ?? 'This place'} isn't in your saved places.");
        } else {
          context.push(thenNow ? AppRoutes.thenNowPath(saved.id) : AppRoutes.placeDetailsPath(saved.id));
        }
      case ApiFailure(:final error):
        showSkyToast(context, error.message);
    }
  }

  String _kicker(Memory m) {
    final now = DateTime.now();
    final date = AppDateFormat.fullDate(m.memoryDate).toUpperCase();
    final years = now.year - m.memoryDate.year;
    if (years > 0 && now.month == m.memoryDate.month && now.day == m.memoryDate.day) {
      return '$date · $years ${years == 1 ? 'YEAR' : 'YEARS'} AGO TODAY';
    }
    return [date, if (m.memoryTime != null) m.memoryTime!].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final memory = widget.memory;
    final cubit = context.read<MemoryDetailsCubit>();
    final tokens = SkyTokens.of(context);
    final fav = memory.isFavourite;
    final favColor = fav ? const Color(0xFFFFE9A8) : tokens.muted;
    final np = _photos.length;
    final h = MediaQuery.sizeOf(context).height;

    return SkyPage(
      controller: _sky,
      layers: [_paint],
      safeTop: true,
      child: Stack(
        children: [
          Positioned.fill(
            child: Semantics(
              label: np > 1 ? 'Photo ${_front + 1} of $np. Drag sideways to turn the photos.' : 'Memory photo',
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: (e) {
                  if (np < 2) return;
                  _dragX = e.position.dx;
                  _va = 0;
                },
                onPointerMove: (e) {
                  final x = _dragX;
                  if (x == null) return;
                  _va = (e.position.dx - x) * .006;
                  _ang += _va;
                  _dragX = e.position.dx;
                },
                onPointerUp: (_) => _dragX = null,
                onPointerCancel: (_) => _dragX = null,
              ),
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
                  onPressed: () => context.canPop() ? context.pop() : context.go(AppRoutes.timeline),
                ),
                const Spacer(),
                GhostButton.round(
                  symbol: '✦',
                  tooltip: fav ? 'Remove from favourites' : 'Add to favourites',
                  color: favColor,
                  borderColor: favColor,
                  glow: fav ? Sky.gold : null,
                  onPressed: cubit.toggleFavourite,
                ),
                const SizedBox(width: 8),
                GhostButton(
                  label: 'Edit',
                  height: 40,
                  onPressed: () async {
                    final changed = await context.push<bool>(AppRoutes.editMemoryPath(memory.id));
                    if (changed == true) cubit.load();
                  },
                ),
              ],
            ),
          ),
          if (np > 1)
            Positioned(
              left: 0,
              right: 0,
              top: h * 410 / Sky.designHeight - MediaQuery.paddingOf(context).top,
              child: IgnorePointer(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < np; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: i == _front ? 18 : 6,
                        height: 6,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(6),
                          color: i == _front ? tokens.accent : tokens.fg.withValues(alpha: .25),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            top: h * 440 / Sky.designHeight - MediaQuery.paddingOf(context).top,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 32),
              children: [
                Text(_kicker(memory), style: Sky.label(color: tokens.accent).copyWith(letterSpacing: 12 * .14)),
                const SizedBox(height: 8),
                Text(memory.title, style: Sky.heading(size: 38, color: tokens.fg, height: 1.02)),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (memory.placeName != null)
                      SkyChip(
                        '◉ ${memory.placeName}',
                        highlight: true,
                        onTap: memory.placeId == null ? null : () => _openPlace(memory, thenNow: false),
                      ),
                    for (final tag in memory.tags) SkyChip(tag),
                    SkyChip(fav ? '★ Favourite' : '☆ Add to favourites', onTap: cubit.toggleFavourite, color: fav ? Sky.gold : null),
                  ],
                ),
                if (memory.placeAddress != null) ...[
                  const SizedBox(height: 10),
                  Text(memory.placeAddress!, style: Sky.body2(size: 13, color: tokens.muted)),
                ],
                if (memory.hasNote) ...[
                  const SizedBox(height: 16),
                  Text(memory.description!, style: Sky.body2(size: 15, height: 1.55, color: tokens.body)),
                ],
                if (memory.placeId != null && _hasThenNow) ...[
                  const SizedBox(height: 16),
                  GlassCard(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    onTap: () => _openPlace(memory, thenNow: true),
                    child: Row(
                      children: [
                        Text('⟷', style: Sky.body2(size: 20, color: tokens.fg)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Then & now', style: Sky.body2(size: 15, weight: FontWeight.w700, color: tokens.fg)),
                              Text('Same spot, then and now', style: Sky.body2(size: 13, color: tokens.muted)),
                            ],
                          ),
                        ),
                        Text('→', style: Sky.body2(size: 16, color: tokens.accent)),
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
