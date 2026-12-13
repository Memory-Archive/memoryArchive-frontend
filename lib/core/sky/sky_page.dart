import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../widgets/app_bottom_nav.dart';
import 'sky_scene.dart';
import 'sky_theme.dart';
import 'sky_widgets.dart';

/// A screen on the living sky: the star field, the screen's own canvas
/// [layers], its widgets in [child], and the bottom nav when [tab] is set.
class SkyPage extends StatelessWidget {
  const SkyPage({
    super.key,
    required this.child,
    this.controller,
    this.layers = const [],
    this.onTick,
    this.tab,
    this.onTapDown,
    this.safeTop = true,
    this.resizeToAvoidBottomInset = true,
  });

  final Widget child;
  final SkyController? controller;
  final List<SkyPaint> layers;
  final void Function(double dt)? onTick;
  final AppTab? tab;
  final void Function(Offset local)? onTapDown;
  final bool safeTop;
  final bool resizeToAvoidBottomInset;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SkyTokens.of(context).day ? Sky.dayBg : Sky.bg,
      resizeToAvoidBottomInset: resizeToAvoidBottomInset,
      body: SkyScene(
        controller: controller,
        layers: layers,
        onTick: onTick,
        onTapDown: onTapDown,
        child: Stack(
          fit: StackFit.expand,
          children: [
            SafeArea(top: safeTop, bottom: tab == null, child: child),
            if (tab != null) Align(alignment: Alignment.bottomCenter, child: AppBottomNav(current: tab!)),
          ],
        ),
      ),
    );
  }
}

/// Space the bottom nav takes, to pad scrolling content above it.
const double skyNavSpace = 110;

/// The row at the top of most screens: a round back (or close) button, an
/// optional centre, and actions on the right.
class SkyTopBar extends StatelessWidget {
  const SkyTopBar({
    super.key,
    this.symbol = '←',
    this.tooltip = 'Back',
    this.onBack,
    this.fallbackRoute,
    this.center,
    this.actions = const [],
    this.showBack = true,
  });

  final String symbol;
  final String tooltip;
  final VoidCallback? onBack;

  /// Where Back goes when there's nothing to pop.
  final String? fallbackRoute;
  final Widget? center;
  final List<Widget> actions;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    void back() {
      if (onBack != null) return onBack!();
      if (context.canPop()) {
        context.pop();
      } else if (fallbackRoute != null) {
        context.go(fallbackRoute!);
      }
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 14, 22, 0),
      child: SizedBox(
        height: 48,
        child: Row(
          children: [
            if (showBack) GhostButton.round(symbol: symbol, tooltip: tooltip, onPressed: back),
            Expanded(child: center ?? const SizedBox()),
            for (var i = 0; i < actions.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              actions[i],
            ],
          ],
        ),
      ),
    );
  }
}
