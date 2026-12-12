import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/helpers/date_format.dart';
import '../../../../core/media/picked_photo.dart';
import '../../../../core/networking/api_result.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/sky/ghost_finger.dart';
import '../../../../core/sky/sky_images.dart';
import '../../../../core/sky/sky_page.dart';
import '../../../../core/sky/sky_scene.dart';
import '../../../../core/sky/sky_theme.dart';
import '../../../../core/sky/sky_widgets.dart';
import '../../domain/repositories/places_repository.dart';

/// Then & Now: two photos of the same spot, one over the other. Drag the
/// stardust divider to wipe between them; "then" is warmed with sepia.
/// The dates come from the photos.
///
/// Comparisons are made on the phone. Saving them needs
/// `POST /media-comparisons`, which answers 501 for now, and photos that are
/// already uploaded, which the server can't receive yet.
class ThenNowScreen extends StatefulWidget {
  const ThenNowScreen({super.key, required this.placeId});

  /// The saved place's id.
  final String placeId;

  @override
  State<ThenNowScreen> createState() => _ThenNowScreenState();
}

class _ThenNowScreenState extends State<ThenNowScreen> {
  final _picker = PhotoPicker();
  final _sky = SkyController();
  final _images = SkyImages();
  PickedPhoto? _then;
  PickedPhoto? _now;
  String? _placeName;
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

  Future<void> _loadPlace() async {
    final result = await getIt<PlacesRepository>().getSavedPlace(widget.placeId);
    if (!mounted) return;
    if (result case ApiSuccess(:final data)) setState(() => _placeName = data.name);
  }

  Future<void> _pick(bool isThen) async {
    try {
      final photo = await _picker.pickOne();
      if (photo == null || !mounted) return;
      setState(() {
        if (isThen) {
          _then = photo;
        } else {
          _now = photo;
        }
      });
      _sky.burst(_sky.at(isThen ? 110 : 280, 360), 30, speed: 4);
    } catch (_) {
      if (mounted) showSkyToast(context, "Couldn't open your photos.");
    }
  }

  String _gap() {
    final a = _then?.metadata.takenAt;
    final b = _now?.metadata.takenAt;
    if (a == null || b == null) return 'years';
    final years = AppDateFormat.yearsAgo(a, b);
    if (years >= 1) return years == 1 ? 'one year' : '${_spell(years)} years';
    final months = (b.year - a.year) * 12 + b.month - a.month;
    return months <= 1 ? 'a few weeks' : '$months months';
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
    final nowImg = _now == null ? null : _images.bytes(_now!, _now!.bytes);
    final thenImg = _then == null ? null : _images.bytes(_then!, _then!.bytes);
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
    final thenAt = _then?.metadata.takenAt;
    final nowAt = _now?.metadata.takenAt;
    String side(String label, PickedPhoto? p, DateTime? at) =>
        p == null ? label : (at == null ? '$label · NO DATE' : '$label · ${AppDateFormat.shortMonthYear(at).toUpperCase()}');
    final size = MediaQuery.sizeOf(context);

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
                    Text(side('THEN', _then, thenAt), style: Sky.label(color: tokens.day ? const Color(0xFFB0702A) : const Color(0xFFFFD9A8)).copyWith(letterSpacing: 12 * .14)),
                    Text(side('NOW', _now, nowAt), style: Sky.label(color: tokens.accent).copyWith(letterSpacing: 12 * .14)),
                  ],
                ),
                const SizedBox(height: 10),
                SkyHeading(before: 'Same spot, ', accent: _gap(), after: ' apart.', size: 32),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: GhostButton(label: _then == null ? 'Choose then' : 'Change then', expand: true, onPressed: () => _pick(true))),
                    const SizedBox(width: 8),
                    Expanded(child: GhostButton(label: _now == null ? 'Choose now' : 'Change now', expand: true, onPressed: () => _pick(false))),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  "Comparisons aren't saved yet: the server can't store photos or comparisons so far.",
                  style: Sky.body2(size: 12, color: tokens.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
