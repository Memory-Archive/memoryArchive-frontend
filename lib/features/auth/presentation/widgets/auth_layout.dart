import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/sky/sky_page.dart';
import '../../../../core/sky/sky_scene.dart';
import '../../../../core/sky/sky_widgets.dart';

/// The widest the password reset forms grow on a big window. Phones in
/// the 390 px design frame are narrower, so they keep the full width.
const double authFormMaxWidth = 440;

/// The frame the auth screens share: the sky, its canvas above, a round back
/// button when there's somewhere to go back to, and the form scrolled in
/// below the drawing so the keyboard never hides a field.
class AuthLayout extends StatelessWidget {
  const AuthLayout({
    super.key,
    required this.controller,
    required this.layers,
    required this.top,
    required this.children,
    this.backSymbol = '←',
    this.onBack,
    this.maxWidth,
  });

  final SkyController controller;
  final List<SkyPaint> layers;

  /// Where the content starts, in the design's 844 px tall frame.
  final double top;
  final List<Widget> children;
  final String backSymbol;
  final VoidCallback? onBack;

  /// Caps the form's width on wide windows (web, tablets) so fields and
  /// lines stay readable. Null keeps the full width.
  final double? maxWidth;

  @override
  Widget build(BuildContext context) {
    final canBack = onBack != null || context.canPop();
    return SkyPage(
      controller: controller,
      layers: layers,
      safeTop: false,
      child: LayoutBuilder(
        builder: (context, box) {
          final topInset = MediaQuery.paddingOf(context).top;
          final start = (top * box.maxHeight / 844).clamp(topInset + 120, double.infinity);
          return Stack(
            children: [
              SingleChildScrollView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.fromLTRB(24, start.toDouble(), 24, 32),
                child: maxWidth == null
                    ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children)
                    : Align(
                        alignment: Alignment.topCenter,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: maxWidth!),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
                        ),
                      ),
              ),
              if (canBack)
                Positioned(
                  left: 22,
                  top: topInset + 22,
                  child: GhostButton.round(
                    symbol: backSymbol,
                    tooltip: backSymbol == '✕' ? 'Close' : 'Back',
                    onPressed: onBack ?? () => context.pop(),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
