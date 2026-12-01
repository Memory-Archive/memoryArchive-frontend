import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../routing/app_routes.dart';
import '../themes/app_palette.dart';
import '../themes/app_spacing.dart';
import '../themes/app_text_styles.dart';
import 'circle_icon_button.dart';

/// Back button + title (+ optional action on the right), used at the top of
/// the inner screens.
class ScreenHeader extends StatelessWidget {
  const ScreenHeader({
    super.key,
    required this.title,
    this.fallbackRoute = AppRoutes.home,
    this.showBack = true,
    this.trailing,
  });

  final String title;

  /// Where Back goes if there is nothing to pop (opened from a link).
  final String fallbackRoute;
  final bool showBack;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Row(
      children: [
        if (showBack) ...[
          CircleIconButton(
            icon: Icons.arrow_back_ios_new,
            tooltip: 'Back',
            background: palette.card,
            foreground: palette.ink,
            onPressed: () => context.canPop() ? context.pop() : context.go(fallbackRoute),
          ),
          AppGap.w10,
        ],
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.display(size: 28, color: palette.ink),
          ),
        ),
        ?trailing,
      ],
    );
  }
}

/// Cancel · title · Save bar used by the form screens (New memory, Edit
/// place...).
class FormHeader extends StatelessWidget {
  const FormHeader({
    super.key,
    required this.title,
    required this.onCancel,
    required this.onSave,
    this.subtitle,
    this.saveLabel = 'Save',
    this.saving = false,
  });

  final String title;
  final String? subtitle;
  final VoidCallback onCancel;

  /// Null greys out the Save button.
  final VoidCallback? onSave;
  final String saveLabel;
  final bool saving;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final enabled = onSave != null && !saving;
    return Row(
      children: [
        TextButton(
          onPressed: onCancel,
          style: TextButton.styleFrom(
            foregroundColor: palette.ink,
            minimumSize: const Size(0, AppSizes.touch),
            padding: const EdgeInsets.symmetric(horizontal: 4),
          ),
          child: Text('Cancel', style: AppTextStyles.body(weight: FontWeight.w700, color: palette.ink)),
        ),
        Expanded(
          child: Column(
            children: [
              Text(title, style: AppTextStyles.display(size: 18, color: palette.ink)),
              if (subtitle != null)
                Text(subtitle!, style: AppTextStyles.body(size: 11, color: palette.muted)),
            ],
          ),
        ),
        FilledButton(
          onPressed: enabled ? onSave : null,
          style: FilledButton.styleFrom(
            backgroundColor: palette.accent,
            foregroundColor: palette.onAccent,
            disabledBackgroundColor: palette.line,
            disabledForegroundColor: palette.muted,
            minimumSize: const Size(76, AppSizes.touch),
            shape: const StadiumBorder(),
          ),
          child: saving
              ? SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2.2, color: palette.onAccent),
                )
              : Text(saveLabel, style: AppTextStyles.body(weight: FontWeight.w700, color: palette.onAccent)),
        ),
      ],
    );
  }
}
