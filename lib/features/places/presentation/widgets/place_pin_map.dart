import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide Path;

import '../../../../core/map/app_map.dart';
import '../../../../core/map/place_lookup.dart';
import '../../../../core/sky/sky_theme.dart';
import '../../../../core/widgets/app_bottom_nav.dart';
import '../cubit/place_pin_cubit.dart';

/// The map with the star pin fixed in the middle. Moving the map moves the
/// spot; the pin lifts while it moves and the label over it says where it is.
///
/// Used in the Add place card and in the full-screen fine-tune view, both
/// reading the same [PlacePinCubit].
class PlacePinMap extends StatefulWidget {
  const PlacePinMap({super.key, this.zoom = 12, this.showZoomButtons = false, this.bottomInset = 0, this.overlay});

  final double zoom;
  final bool showZoomButtons;

  /// Space at the bottom covered by something (the fine-tune sheet), so the
  /// controls sit above it.
  final double bottomInset;

  /// Drawn over the map, under the pin (e.g. the search bar).
  final Widget? overlay;

  @override
  State<PlacePinMap> createState() => _PlacePinMapState();
}

class _PlacePinMapState extends State<PlacePinMap> with SingleTickerProviderStateMixin {
  final _map = MapController();
  late final AnimationController _fly = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
    ..addListener(_flyStep);
  LatLng? _from, _to;
  double _fromZoom = 0, _toZoom = 0;
  bool _ready = false;

  @override
  void dispose() {
    _fly.dispose();
    _map.dispose();
    super.dispose();
  }

  void _flyTo(LatLng to, double? zoom) {
    if (!_ready) return;
    final camera = _map.camera;
    _from = camera.center;
    _to = to;
    _fromZoom = camera.zoom;
    _toZoom = zoom ?? camera.zoom;
    // Far jumps go straight there; a slow pan across a country looks broken.
    if (const Distance().as(LengthUnit.Kilometer, _from!, to) > 300) {
      _map.move(to, _toZoom);
      return;
    }
    _fly.forward(from: 0);
  }

  void _flyStep() {
    if (_from == null || _to == null) return;
    final t = easeInOut(_fly.value);
    // Zoom out a little mid-flight, like a camera pulling back.
    final dip = math.sin(t * math.pi) * .8;
    _map.move(lerpLatLng(_from!, _to!, t), _fromZoom + (_toZoom - _fromZoom) * t - dip);
  }

  void _zoomBy(double delta) {
    final camera = _map.camera;
    _map.move(camera.center, (camera.zoom + delta).clamp(3, 18));
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<PlacePinCubit>();
    final tokens = SkyTokens.of(context);
    return BlocListener<PlacePinCubit, PlacePinState>(
      listenWhen: (a, b) => a.flight != b.flight,
      listener: (_, state) => _flyTo(state.center, state.flyZoom),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final pinY = constraints.maxHeight / 2;
          return Stack(
            children: [
              Positioned.fill(
                child: AppMap(
                  mapController: _map,
                  initialCenter: cubit.state.center,
                  initialZoom: widget.zoom,
                  onPositionChanged: (camera, hasGesture) {
                    if (!_ready) {
                      _ready = true;
                    }
                    if (hasGesture) {
                      _fly.stop();
                      cubit.moved(camera.center);
                    }
                  },
                ),
              ),
              if (widget.overlay != null) widget.overlay!,
              // The pin and its label, centred on the spot.
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: pinY,
                child: IgnorePointer(
                  child: BlocBuilder<PlacePinCubit, PlacePinState>(
                    buildWhen: (a, b) => a.name != b.name || a.spot != b.spot,
                    builder: (context, state) => _PinWithLabel(state: state),
                  ),
                ),
              ),
              Positioned(
                right: 12,
                bottom: 28 + widget.bottomInset,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    MapRoundButton(
                      tooltip: 'Use my current location',
                      onPressed: cubit.useMyLocation,
                      child: BlocBuilder<PlacePinCubit, PlacePinState>(
                        buildWhen: (a, b) => a.locating != b.locating,
                        builder: (context, state) => state.locating
                            ? SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2, color: tokens.accent))
                            : SkyIconView(SkyIcon.locate, color: tokens.accent, size: 20),
                      ),
                    ),
                    if (widget.showZoomButtons) ...[
                      const SizedBox(height: 10),
                      MapRoundButton(tooltip: 'Zoom in', onPressed: () => _zoomBy(1), child: Text('+', style: Sky.body2(size: 20, color: tokens.fg))),
                      const SizedBox(height: 10),
                      MapRoundButton(tooltip: 'Zoom out', onPressed: () => _zoomBy(-1), child: Text('–', style: Sky.body2(size: 20, color: tokens.fg))),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The star pin, lifted while the map moves, with the label above it.
class _PinWithLabel extends StatelessWidget {
  const _PinWithLabel({required this.state});

  final PlacePinState state;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    final lifted = state.name == PinName.moving;
    final spot = state.spot;
    final (String title, String? subtitle) = switch (state.name) {
      PinName.starting || PinName.finding => ('Finding name…', null),
      PinName.moving => ('Release to place your star', null),
      PinName.found => (spot!.name, spot.area),
      PinName.none => ('A spot with no name yet', 'Name it below'),
    };
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: Container(
            key: ValueKey('$title|$subtitle'),
            constraints: const BoxConstraints(maxWidth: 230),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(
              color: tokens.day ? const Color(0xF2FFFFFF) : const Color(0xF20A1219),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: tokens.cardBorder),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Sky.body2(size: subtitle == null ? 12 : 13, weight: FontWeight.w700, color: tokens.fg),
                ),
                if (subtitle != null)
                  Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: Sky.body2(size: 11, color: tokens.muted)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        AnimatedSlide(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          offset: Offset(0, lifted ? -.25 : 0),
          child: StarPin(color: tokens.accent, ink: tokens.day ? Colors.white : Sky.onMint),
        ),
        // The pin's point is the spot: the Column ends exactly at the centre.
      ],
    );
  }
}

/// A teardrop pin with a four-point star, its point at the bottom centre.
class StarPin extends StatelessWidget {
  const StarPin({super.key, required this.color, required this.ink, this.size = 34});

  final Color color;
  final Color ink;
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size(size, size * 1.3), painter: _StarPinPainter(color, ink));
}

class _StarPinPainter extends CustomPainter {
  _StarPinPainter(this.color, this.ink);

  final Color color;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, r = w / 2;
    final c = Offset(r, r);
    canvas.drawCircle(c, r * 1.1, Paint()
      ..color = color.withValues(alpha: .35)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
    final body = Path()
      ..addOval(Rect.fromCircle(center: c, radius: r))
      ..moveTo(r - r * .55, r + r * .8)
      ..lineTo(r, size.height)
      ..lineTo(r + r * .55, r + r * .8)
      ..close();
    canvas.drawPath(body, Paint()..color = color);
    final s = r * .55;
    final star = Path()
      ..moveTo(c.dx, c.dy - s)
      ..quadraticBezierTo(c.dx, c.dy, c.dx + s, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + s)
      ..quadraticBezierTo(c.dx, c.dy, c.dx - s, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - s)
      ..close();
    canvas.drawPath(star, Paint()..color = ink);
  }

  @override
  bool shouldRepaint(_StarPinPainter old) => old.color != color || old.ink != ink;
}

/// A round 40 px button that reads well over map tiles.
class MapRoundButton extends StatelessWidget {
  const MapRoundButton({super.key, required this.tooltip, required this.onPressed, required this.child});

  final String tooltip;
  final VoidCallback onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        excludeSemantics: true,
        child: GestureDetector(
          onTap: onPressed,
          child: Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: tokens.day ? const Color(0xF2FFFFFF) : const Color(0xE60A1219),
              border: Border.all(color: tokens.day ? tokens.fieldBorder : const Color(0x596EF0C2)),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
