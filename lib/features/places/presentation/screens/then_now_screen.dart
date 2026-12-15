import 'dart:math' as math;

import 'package:flutter/material.dart';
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
import '../../../memories/domain/repositories/memories_repository.dart';
import '../../domain/entities/then_now_pair.dart';
import '../../domain/repositories/places_repository.dart';

/// Then & Now (DAW-53): two photos from the memories at a place, one over
/// the other. Drag the stardust divider to wipe between them; "then" is
/// warmed with sepia. The dates are the memories' dates.
///
/// The app makes it by itself, like "On this day" in a gallery: the oldest
/// and the newest photo from the place's memories (`GET /memories?placeId=`),
/// only when they're from two memories on different days. Nobody picks
/// photos. The photos are the memories' uploaded photos
/// (`media[].secureUrl`); mock mode uses sample photos.
///
/// Place details and the home sky only offer it when there is a pair, so
/// the empty message only shows when opened another way.
///
/// Nothing is saved: the pair is made again from the memories each time,
/// so `POST /media-comparisons` isn't needed.
class ThenNowScreen extends StatefulWidget {
  const ThenNowScreen({super.key, required this.placeId});

  /// The saved place's id.
  final String placeId;

  @override
  State<ThenNowScreen> createState() => _ThenNowScreenState();
}

class _ThenNowScreenState extends State<ThenNowScreen> {
  final _sky = SkyController();
  final _images = SkyImages();
  MemoryPhoto? _then;
  MemoryPhoto? _now;
  String? _placeName;

  /// Photos from the memories here, oldest first.
  List<MemoryPhoto> _photos = const [];
  bool _hasPair = false;
  bool _loading = true;
  String? _error;

  /// How many memories at a place are searched for photos.
  static const int _memoryLimit = 50;
  double _split = .5, _tgt = .5, _last = .5;
  bool _dragging = false;

  static const double _top = 80, _bot = 640;

  static const _sepia = ColorFilter.matrix([
    .70, .45, .11, 0, 0, //
    .27, .73, .10, 0, 0, //
    .21, .40, .52, 0, 0, //
    0, 0, 0, 1, 0,
  ]);

  @override
  void initState() {
    super.initState();
    _loadPlace();
    _sky.hints([
      GhostHint(GhostKind.drag, [() => _sky.at(195, 360), () => _sky.at(70, 360), () => _sky.at(320, 360), () => _sky.at(195, 360)],
          label: 'slide', when: () => _then != null && _now != null),
    ], max: 3);
  }

  @override
  void dispose() {
    _images.dispose();
    _sky.dispose();
    super.dispose();
  }

  /// The saved place, then the photos from its memories. Starts with the
  /// oldest as "then" and the newest as "now".
  Future<void> _loadPlace() async {
    final result = await getIt<PlacesRepository>().getSavedPlace(widget.placeId);
    if (!mounted) return;
    switch (result) {
      case ApiFailure(:final error):
        setState(() {
          _loading = false;
          _error = error.message;
        });
      case ApiSuccess(:final data):
        setState(() => _placeName = data.name);
        final memories = await getIt<MemoriesRepository>().getPage(limit: _memoryLimit, placeId: data.place.id);
        if (!mounted) return;
        setState(() {
          _loading = false;
          switch (memories) {
            case ApiFailure(:final error):
              _error = error.isNotImplemented ? "Memories can't be loaded yet." : error.message;
            case ApiSuccess(data: final page):
              _photos = MemoryPhoto.fromMemories(page.items);
              final pair = ThenNowPair.find(page.items, placeId: data.place.id);
              _hasPair = pair != null;
              if (pair != null) {
                _then = pair.then;
                _now = pair.now;
                _sky.burst(_sky.at(195, 360), 30, speed: 4);
              }
          }
        });
    }
  }

  /// Message when there's nothing to compare yet, or null.
  String? get _emptyMessage {
    if (_loading) return null;
    if (_error != null) return _error;
    if (_photos.isEmpty) return 'No photos here yet. Add a memory with photos to compare.';
    if (!_hasPair) return 'Then & Now shows up by itself once you have two memories with photos here, from different days.';
    return null;
  }

  String _gap() {
    final a = _then?.date;
    final b = _now?.date;
    if (a == null || b == null) return 'years';
    final years = AppDateFormat.yearsAgo(a, b);
    if (years >= 1) return years == 1 ? 'one year' : '${_spell(years)} years';
    final months = (b.year - a.year) * 12 + b.month - a.month;
    if (months >= 2) return '$months months';
    final days = DateTime(b.year, b.month, b.day).difference(DateTime(a.year, a.month, a.day)).inDays;
    if (days >= 14) return '${_spell((days / 7).round())} weeks';
    return days <= 1 ? 'one day' : '${_spell(days)} days';
  }

  static String _spell(int n) =>
      const ['zero', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', 'nine', 'ten'].elementAtOrNull(n) ?? '$n';

  void _paint(Canvas canvas, Size size, SkyController sky) {
    final dt = sky.dt;
    final day = sky.day > .5;
    final u = sky.s;
    _split += (_tgt - _split) * math.min(1, .25 * dt);
    final x0 = 14.0, w = size.width - 28;
    final top = sky.ay(_top), bot = sky.ay(_bot), h = bot - top;
    final sx = x0 + _split * w;
    final v = (_split - _last) * w;
    _last = _split;
    final frame = RRect.fromRectAndRadius(Rect.fromLTWH(x0, top, w, h), Radius.circular(26 * u));
    final empty = day ? Sky.dayBgGlow : Sky.bgGlow;

    canvas.save();
    canvas.clipRRect(frame);
    final nowImg = _images.image(_now?.url);
    final thenImg = _images.image(_then?.url);
    if (nowImg != null) {
      drawCover(canvas, nowImg, frame.outerRect);
    } else {
      canvas.drawRect(frame.outerRect, Paint()..color = empty);
      drawSkyText(canvas, 'Now', Offset(x0 + w * .75, top + h / 2), Sky.heading(size: 22, color: day ? Sky.dayMuted : Sky.muted), alpha: .7);
    }
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(x0, top, math.max(x0, sx), bot));
    if (thenImg != null) {
      drawCover(canvas, thenImg, frame.outerRect, paint: Paint()..colorFilter = _sepia);
    } else {
      canvas.drawRect(frame.outerRect, Paint()..color = const Color(0xFF2A2418));
      drawSkyText(canvas, 'Then', Offset(x0 + w * .25, top + h / 2), Sky.heading(size: 22, color: const Color(0xFFFFD9A8)), alpha: .7);
    }
    canvas.drawRect(frame.outerRect, Paint()..color = const Color(0x1FFFC88C));
    canvas.restore();
    canvas.restore();

    // The stardust divider.
    final band = Rect.fromLTRB(sx - 12, top, sx + 12, bot);
    canvas.drawRect(
        band,
        Paint()
          ..shader = const LinearGradient(colors: [Color(0x006EF0C2), Color(0xE6C8FFEB), Color(0x006EF0C2)]).createShader(band));
    for (var i = 0; i < 2 + v.abs() * 2; i++) {
      sky.particles.add(SkyParticle(sx + (sky.rnd() - .5) * 6, top + sky.rnd() * h, -v * .3 + (sky.rnd() - .5) * 1.5, (sky.rnd() - .5))..life = .7);
    }
    final mid = Offset(sx, (top + bot) / 2);
    canvas.drawCircle(mid, 22, Paint()..color = day ? Sky.dayStar : Sky.mint);
    drawSkyText(canvas, '⟷', mid + const Offset(0, 6), Sky.body2(size: 18, weight: FontWeight.w700, color: Sky.onMint));
    drawStar(canvas, mid.dx, mid.dy, 4, .6, day: sky.day);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    String side(String label, MemoryPhoto? p) => p == null ? label : '$label · ${AppDateFormat.shortMonthYear(p.date).toUpperCase()}';
    final size = MediaQuery.sizeOf(context);
    final empty = _emptyMessage;

    return SkyPage(
      controller: _sky,
      layers: [_paint],
      child: Stack(
        children: [
          Positioned.fill(
            child: Semantics(
              label: 'Then and now. Drag sideways to wipe between the two photos.',
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: (e) {
                  final y = e.position.dy;
                  if (y > _sky.ay(_top) && y < _sky.ay(_bot)) {
                    _dragging = true;
                    _tgt = ((e.position.dx - 14) / (size.width - 28)).clamp(0.0, 1.0);
                  }
                },
                onPointerMove: (e) {
                  if (_dragging) _tgt = ((e.position.dx - 14) / (size.width - 28)).clamp(0.0, 1.0);
                },
                onPointerUp: (_) => _dragging = false,
                onPointerCancel: (_) => _dragging = false,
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
                  onPressed: () => Navigator.of(context).canPop() ? Navigator.of(context).pop() : GoRouter.of(context).go(AppRoutes.places),
                ),
                const Spacer(),
                if (_placeName != null) Flexible(child: SkyChip(_placeName!)),
              ],
            ),
          ),
          Positioned(
            left: 22,
            right: 22,
            bottom: 24,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(side('THEN', _then), style: Sky.label(color: tokens.day ? const Color(0xFFB0702A) : const Color(0xFFFFD9A8)).copyWith(letterSpacing: 12 * .14)),
                    Text(side('NOW', _now), style: Sky.label(color: tokens.accent).copyWith(letterSpacing: 12 * .14)),
                  ],
                ),
                const SizedBox(height: 10),
                if (_then != null && _now != null)
                  SkyHeading(before: 'Same spot, ', accent: _gap(), after: ' apart.', size: 32)
                else
                  const SkyHeading(before: 'Then ', accent: '& now', size: 32),
                const SizedBox(height: 12),
                if (_loading)
                  const SizedBox(height: 48, child: SkyLoader())
                else if (empty != null)
                  Text(empty, style: Sky.body2(size: 14, color: tokens.muted))
                else
                  Text(
                    '${_then!.memoryTitle}  →  ${_now!.memoryTitle}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Sky.body2(size: 14, color: tokens.body),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
