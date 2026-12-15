import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/helpers/date_format.dart';
import '../../../../core/networking/media_url.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/sky/ghost_finger.dart';
import '../../../../core/sky/sky_images.dart';
import '../../../../core/sky/sky_page.dart';
import '../../../../core/sky/sky_scene.dart';
import '../../../../core/sky/sky_theme.dart';
import '../../../../core/sky/sky_widgets.dart';
import '../../../memories/domain/repositories/memories_repository.dart';
import '../../../places/domain/repositories/places_repository.dart';
import '../cubit/favourites_cubit.dart';

/// Favourites: "Your brightest stars". Starred memories and places hang on
/// a gold ring that turns (drag sideways); the one in front shows its name
/// with Open. Star things from Memory details and Place details.
class FavouritesScreen extends StatelessWidget {
  const FavouritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => FavouritesCubit(getIt<MemoriesRepository>(), getIt<PlacesRepository>())..load(),
      child: const _FavouritesView(),
    );
  }
}

class _Fav {
  const _Fav({required this.id, required this.title, required this.when, required this.meta, required this.image, required this.place});

  final String id;
  final String title;
  final String when;
  final String meta;
  final String? image;
  final bool place;
}

class _FavouritesView extends StatefulWidget {
  const _FavouritesView();

  @override
  State<_FavouritesView> createState() => _FavouritesViewState();
}

class _FavouritesViewState extends State<_FavouritesView> {
  final _sky = SkyController();
  final _images = SkyImages();
  List<_Fav> _items = [];
  double _ang = 0, _va = 0;
  double? _lx;
  int _front = -1;

  static const double _cy = 330;

  @override
  void initState() {
    super.initState();
    _sky.hints([
      GhostHint(GhostKind.drag, [() => _sky.at(290, 300), () => _sky.at(100, 300)], label: 'turn', when: () => _items.length > 1),
    ], max: 3);
  }

  @override
  void dispose() {
    _images.dispose();
    _sky.dispose();
    super.dispose();
  }

  List<_Fav> _collect(FavouritesState s) => [
        for (final m in s.memories.items)
          _Fav(
            id: m.id,
            title: m.title,
            when: AppDateFormat.fullDate(m.memoryDate).toUpperCase(),
            meta: m.placeName ?? 'A memory',
            image: m.coverImage,
            place: false,
          ),
        for (final p in s.places.items)
          _Fav(
            id: p.id,
            title: p.name,
            when: 'PLACE · ${p.status.label.toUpperCase()}',
            meta: p.place.address ?? 'A place',
            // The saved place's cover photo (DAW-144), if it has one.
            image: resolveMediaUrl(p.coverUrl),
            place: true,
          ),
      ];

  void _paint(Canvas canvas, Size size, SkyController sky) {
    final dt = sky.dt, t = sky.t, u = sky.s;
    final n = _items.length;
    if (n == 0) return;
    final cx = size.width / 2, cy = sky.at(0, _cy).dy;
    if (_lx == null) {
      _ang += _va * dt;
      _va *= math.pow(.94, dt).toDouble();
      final step = 6.28318 / n;
      if (_va.abs() < .005) _ang += ((_ang / step).round() * step - _ang) * .08 * dt;
    }
    const gold = Sky.goldSoft;
    canvas.drawOval(
        Rect.fromCenter(center: Offset(cx, cy), width: 280 * u, height: 52 * u),
        Paint()
          ..style = PaintingStyle.stroke
          ..color = gold.withValues(alpha: .35));
    final glow = Offset(cx, cy - 60 * u);
    canvas.drawCircle(
        glow,
        200 * u,
        Paint()
          ..shader = RadialGradient(colors: const [Color(0x2EFFD778), Color(0x00FFD778)]).createShader(Rect.fromCircle(center: glow, radius: 200 * u)));
    final list = [
      for (var i = 0; i < n; i++)
        (i: i, z: n == 1 ? 1.0 : math.cos(_ang + i * 6.28318 / n), x: cx + (n == 1 ? 0 : math.sin(_ang + i * 6.28318 / n) * 140 * u), y: cy - (n == 1 ? 1 : math.cos(_ang + i * 6.28318 / n)) * 26 * u),
    ]..sort((a, b) => a.z.compareTo(b.z));
    for (final q in list) {
      final f = _items[q.i];
      final s = (.5 + (q.z + 1) * .32) * u;
      final r = 46 * s, y = q.y - 70 * s;
      final a = (.4 + (q.z + 1) * .3).clamp(0.0, 1.0);
      final line = Paint()..color = gold.withValues(alpha: a);
      canvas.drawLine(Offset(q.x, q.y), Offset(q.x, y + r), line);
      for (var k = 0; k < 6; k++) {
        final ang = k * 1.047 + t * .5;
        canvas.drawLine(Offset(q.x + math.cos(ang) * (r + 2), y + math.sin(ang) * (r + 2)),
            Offset(q.x + math.cos(ang) * (r + 10 * s), y + math.sin(ang) * (r + 10 * s)), line);
      }
      final circle = Rect.fromCircle(center: Offset(q.x, y), radius: r);
      canvas.save();
      canvas.clipPath(Path()..addOval(circle));
      final img = _images.image(f.image);
      if (img != null) {
        drawCover(canvas, img, circle, paint: Paint()..color = Color.fromRGBO(255, 255, 255, a));
      } else {
        canvas.drawRect(circle, Paint()..color = const Color(0xFF2A2412).withValues(alpha: a));
        drawSkyText(canvas, f.place ? '◉' : '✦', Offset(q.x, y + r * .3), Sky.body2(size: r * .8, color: gold), alpha: a);
      }
      canvas.restore();
      canvas.drawCircle(
          Offset(q.x, y),
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = q.z > .9 ? 3 : 1.5
            ..color = gold.withValues(alpha: a));
      drawStar(canvas, q.x, q.y, 1.5 + (q.z + 1), 1, sprite: StarSprite.gold);
    }
    final fi = list.last.i;
    if (fi != _front) {
      _front = fi;
      sky.burst(Offset(cx, cy - 70 * u), 16, speed: 3, color: Sky.gold);
      HapticFeedback.selectionClick();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    final size = MediaQuery.sizeOf(context);
    final top = MediaQuery.paddingOf(context).top;
    return BlocBuilder<FavouritesCubit, FavouritesState>(
      builder: (context, state) {
        final items = _collect(state);
        if (items.map((f) => f.id).join() != _items.map((f) => f.id).join()) {
          _items = items;
          _front = -1;
          _ang = 0;
        } else {
          _items = items;
        }
        final loading = state.memories.loading && state.places.loading;
        final comingSoon = state.memories.comingSoon && state.places.comingSoon;
        final error = state.memories.error ?? state.places.error;
        final front = _front >= 0 && _front < _items.length ? _items[_front] : null;
        final dark = !tokens.day;

        return SkyPage(
          controller: _sky,
          layers: [_paint],
          child: Stack(
            children: [
              Positioned.fill(
                child: Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (e) {
                    _lx = e.position.dx;
                    _va = 0;
                  },
                  onPointerMove: (e) {
                    final lx = _lx;
                    if (lx == null) return;
                    _va = (e.position.dx - lx) * .008;
                    _ang += _va;
                    _lx = e.position.dx;
                  },
                  onPointerUp: (_) => _lx = null,
                  onPointerCancel: (_) => _lx = null,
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
                    Text(
                      loading ? 'FAVOURITES' : 'FAVOURITES · ${_items.length}',
                      style: Sky.label(color: tokens.muted).copyWith(letterSpacing: 12 * .16),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 22,
                right: 22,
                top: 78,
                child: IgnorePointer(
                  child: Text.rich(
                    TextSpan(children: [
                      const TextSpan(text: 'Your '),
                      TextSpan(
                        text: 'brightest',
                        style: TextStyle(
                          color: dark ? Sky.goldSoft : const Color(0xFFB07A10),
                          shadows: dark ? const [Shadow(color: Color(0xFFFFC85A), blurRadius: 24)] : null,
                        ),
                      ),
                      const TextSpan(text: ' stars'),
                    ]),
                    style: Sky.heading(size: 36, color: tokens.fg),
                  ),
                ),
              ),
              if (loading)
                const Center(child: SkyLoader())
              else if (_items.isEmpty)
                Positioned(
                  left: 22,
                  right: 22,
                  top: size.height * 300 / Sky.designHeight - top,
                  child: comingSoon
                      ? const SkyMessage(title: 'Coming soon', message: "Favourites will show here once the server's part is ready.")
                      : error != null
                          ? SkyMessage(title: "Favourites didn't load", message: error.message, action: 'Try again', onAction: context.read<FavouritesCubit>().load)
                          : const SkyMessage(
                              title: 'Nothing starred yet',
                              symbol: '★',
                              message: 'Tap ✦ on a memory or a place to keep it here.',
                            ),
                ),
              if (front != null) ...[
                Positioned(
                  left: 22,
                  right: 22,
                  top: size.height * 520 / Sky.designHeight - top,
                  child: IgnorePointer(
                    child: Rise(
                      key: ValueKey(front.id),
                      child: Column(
                        children: [
                          Text(front.when,
                              textAlign: TextAlign.center,
                              style: Sky.label(color: dark ? Sky.goldSoft : const Color(0xFFB07A10)).copyWith(letterSpacing: 12 * .14)),
                          const SizedBox(height: 6),
                          Text(front.title, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: Sky.heading(size: 30, color: tokens.fg)),
                          const SizedBox(height: 6),
                          Text(front.meta, textAlign: TextAlign.center, style: Sky.body2(size: 15, color: tokens.muted)),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 22,
                  right: 22,
                  bottom: 40,
                  child: _GoldButton(
                    label: front.place ? 'Open place' : 'Open memory',
                    onPressed: () async {
                      await context.push(front.place ? AppRoutes.placeDetailsPath(front.id) : AppRoutes.memoryDetailsPath(front.id));
                      if (context.mounted) context.read<FavouritesCubit>().load();
                    },
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _GoldButton extends StatelessWidget {
  const _GoldButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onPressed,
        child: Container(
          height: 54,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Sky.goldSoft,
            borderRadius: BorderRadius.circular(999),
            boxShadow: const [BoxShadow(color: Color(0x80FFC85A), blurRadius: 26)],
          ),
          child: Text(label, style: Sky.body2(size: 16, weight: FontWeight.w700, color: Sky.onMint)),
        ),
      ),
    );
  }
}
