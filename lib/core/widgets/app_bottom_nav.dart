import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../routing/app_routes.dart';
import '../themes/app_colors.dart';
import '../themes/app_palette.dart';
import '../themes/app_text_styles.dart';

enum AppTab { home, timeline, places, profile }

/// Bottom bar from the designs: a floating rounded pill with a thin outline
/// and no shadow. Home · Timeline · (+) · Places · Profile, with the green +
/// in the exact middle.
///
/// Other tabs show an outline icon only. The current tab is filled light
/// green with a dark green outline and its name under it.
class AppBottomNav extends StatelessWidget {
  const AppBottomNav({super.key, required this.current});

  final AppTab current;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 22),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
        child: Container(
          height: 64,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: palette.card,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: palette.line),
          ),
          child: Row(
            children: [
              _NavItem(
                tab: AppTab.home,
                current: current,
                outline: Icons.home_outlined,
                filled: Icons.home_rounded,
                label: 'Home',
                route: AppRoutes.home,
              ),
              _NavItem(
                tab: AppTab.timeline,
                current: current,
                outline: Icons.photo_library_outlined,
                filled: Icons.photo_library,
                label: 'Timeline',
                route: AppRoutes.timeline,
              ),
              const Expanded(child: Center(child: _CreateButton())),
              _NavItem(
                tab: AppTab.places,
                current: current,
                outline: Icons.location_on_outlined,
                filled: Icons.location_on,
                label: 'Places',
                route: AppRoutes.places,
              ),
              _NavItem(
                tab: AppTab.profile,
                current: current,
                outline: Icons.person_outline_rounded,
                filled: Icons.person_rounded,
                label: 'Profile',
                route: AppRoutes.profile,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.tab,
    required this.current,
    required this.outline,
    required this.filled,
    required this.label,
    required this.route,
  });

  final AppTab tab;
  final AppTab current;
  final IconData outline;
  final IconData filled;
  final String label;
  final String route;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final selected = tab == current;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final strong = dark ? AppColors.darkAccent : AppColors.greenDark;
    final fill = dark ? AppColors.darkAccentSoft : AppColors.mintStrong;

    // Duotone: the filled icon in light green, with the outline icon drawn
    // on top in dark green.
    final Widget icon = selected
        ? Stack(
            alignment: Alignment.center,
            children: [
              Icon(filled, size: 24, color: fill),
              Icon(outline, size: 24, color: strong),
            ],
          )
        : Icon(outline, size: 24, color: palette.muted);

    return Expanded(
      child: Semantics(
        selected: selected,
        button: true,
        label: label,
        excludeSemantics: true,
        child: InkResponse(
          onTap: selected ? null : () => context.go(route),
          radius: 28,
          child: SizedBox(
            height: 64,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                icon,
                if (selected) ...[
                  const SizedBox(height: 2),
                  Text(label, style: AppTextStyles.body(size: 11, weight: FontWeight.w700, color: strong)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CreateButton extends StatelessWidget {
  const _CreateButton();

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'New memory',
      child: Material(
        color: AppColors.green,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push(AppRoutes.createMemory),
          child: const SizedBox(
            width: 48,
            height: 48,
            child: Icon(Icons.add_rounded, color: AppColors.onGreen, size: 26, semanticLabel: 'New memory'),
          ),
        ),
      ),
    );
  }
}
