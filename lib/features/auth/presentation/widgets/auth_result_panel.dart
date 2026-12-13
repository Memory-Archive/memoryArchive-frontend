import 'package:flutter/material.dart';

import '../../../../core/themes/app_palette.dart';
import '../../../../core/themes/app_spacing.dart';
import '../../../../core/themes/app_text_styles.dart';

/// The end state of the password reset screens ("Check your inbox", "This
/// link doesn't work anymore"): a tilted note card, a title, a message and
/// the actions under it.
class AuthResultPanel extends StatelessWidget {
  const AuthResultPanel({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    required this.actions,
    this.note = 'a way back in',
    this.banner,
  });

  final IconData icon;
  final String title;
  final String message;

  /// Handwritten words on the card.
  final String note;

  /// Shown above the actions, for example an error after "Send again".
  final Widget? banner;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Transform.rotate(
            angle: -0.035,
            child: Container(
              width: 220,
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 22),
              decoration: BoxDecoration(
                color: palette.card,
                boxShadow: [
                  BoxShadow(
                    color: palette.ink.withValues(alpha: 0.14),
                    blurRadius: 30,
                    offset: const Offset(0, 14),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon, size: 34, color: palette.accent),
                  AppGap.h10,
                  Text(note, style: AppTextStyles.hand(size: 24, color: palette.ink)),
                ],
              ),
            ),
          ),
        ),
        AppGap.h32,
        Semantics(
          header: true,
          liveRegion: true,
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: AppTextStyles.display(size: 30, color: palette.ink),
          ),
        ),
        AppGap.h10,
        Text(
          message,
          textAlign: TextAlign.center,
          style: AppTextStyles.body(color: palette.muted, height: 1.45),
        ),
        AppGap.h32,
        if (banner != null) ...[banner!, AppGap.h12],
        for (var i = 0; i < actions.length; i++) ...[
          if (i > 0) AppGap.h8,
          actions[i],
        ],
      ],
    );
  }
}

/// The lock or key tile above the title of the password reset screens.
class AuthIconTile extends StatelessWidget {
  const AuthIconTile({super.key, required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Align(
      alignment: Alignment.centerLeft,
      child: ExcludeSemantics(
        child: Container(
          width: 88,
          height: 88,
          decoration: BoxDecoration(
            color: palette.accentSoft,
            borderRadius: BorderRadius.circular(26),
          ),
          child: Icon(icon, size: 40, color: palette.accent),
        ),
      ),
    );
  }
}
