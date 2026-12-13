import 'package:flutter/material.dart';

import '../../../../core/sky/sky_theme.dart';
import '../../../../core/sky/sky_widgets.dart';

/// The result note under a password reset form ("Comet delivered ✦", "Not
/// available yet"). Built like [SkyComingSoon]: a glass card with a mint
/// border, an optional symbol, a bold line, a muted line, then its links in
/// a row that wraps on narrow screens.
class AuthNote extends StatelessWidget {
  const AuthNote({super.key, required this.title, required this.message, this.symbol, this.actions = const []});

  final String title;

  /// Muted body text. Child spans can bold a part (the email it went to).
  final InlineSpan message;
  final String? symbol;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: Sky.body2(size: 15, weight: FontWeight.w700, color: tokens.fg)),
        ),
        const SizedBox(height: 4),
        Text.rich(
          TextSpan(style: Sky.body2(size: 14, color: tokens.muted, height: 1.45), children: [message]),
        ),
        if (actions.isNotEmpty) ...[
          const SizedBox(height: 6),
          Wrap(spacing: 20, runSpacing: 0, children: actions),
        ],
      ],
    );
    return Semantics(
      liveRegion: true,
      child: GlassCard(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
        borderColor: tokens.accent.withValues(alpha: .35),
        child: symbol == null
            ? body
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(symbol!, style: Sky.body2(size: 18, color: tokens.accent)),
                  const SizedBox(width: 10),
                  Expanded(child: body),
                ],
              ),
      ),
    );
  }
}
