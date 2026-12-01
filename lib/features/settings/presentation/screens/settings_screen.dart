import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/preferences/theme_controller.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/security/app_lock_service.dart';
import '../../../../core/themes/app_palette.dart';
import '../../../../core/themes/app_spacing.dart';
import '../../../../core/themes/app_text_styles.dart';
import '../../../../core/widgets/screen_header.dart';
import '../cubit/settings_cubit.dart';
import '../widgets/change_password_sheet.dart';

/// Settings: account, appearance (light / dark / system), app lock, about
/// and Log out.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = getIt<ThemeController>();
    final lock = getIt<AppLockService>();
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
          children: [
            const ScreenHeader(title: 'Settings', fallbackRoute: AppRoutes.profile),
            AppGap.h12,
            const _SectionTitle('ACCOUNT'),
            _Group(children: [
              _Row(label: 'Edit profile', onTap: () => context.push(AppRoutes.editProfile)),
              _Row(label: 'Change password', onTap: () => showChangePasswordSheet(context)),
            ]),
            const _SectionTitle('APPEARANCE'),
            ValueListenableBuilder<ThemeMode>(
              valueListenable: theme,
              builder: (context, mode, _) => SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(value: ThemeMode.light, label: Text('Light'), icon: Icon(Icons.light_mode_outlined)),
                  ButtonSegment(value: ThemeMode.dark, label: Text('Dark'), icon: Icon(Icons.dark_mode_outlined)),
                  ButtonSegment(value: ThemeMode.system, label: Text('System'), icon: Icon(Icons.phone_iphone)),
                ],
                selected: {mode},
                showSelectedIcon: false,
                onSelectionChanged: (selection) => theme.setMode(selection.first),
              ),
            ),
            const _SectionTitle('SECURITY'),
            ListenableBuilder(
              listenable: lock,
              builder: (context, _) => _Group(children: [
                SwitchListTile(
                  value: lock.isEnabled,
                  activeTrackColor: palette.accent,
                  title: Text('App lock', style: AppTextStyles.body(color: palette.ink)),
                  subtitle: Text(
                    'Ask for your PIN when the app opens',
                    style: AppTextStyles.body(size: 13, color: palette.muted),
                  ),
                  onChanged: (on) => on ? context.push(AppRoutes.appLock) : lock.disable(),
                ),
                if (lock.isEnabled) _Row(label: 'Change PIN', onTap: () => context.push(AppRoutes.appLock)),
              ]),
            ),
            const _SectionTitle('ABOUT'),
            const _Group(children: [
              _Row(label: 'About ${AppStrings.appName}'),
              _Row(label: 'Terms and privacy policy'),
              _Row(label: 'App version', trailing: AppStrings.appVersion),
            ]),
            AppGap.h32,
            BlocBuilder<SettingsCubit, bool>(
              builder: (context, loggingOut) => OutlinedButton(
                onPressed: loggingOut ? null : () => context.read<SettingsCubit>().logout(),
                style: OutlinedButton.styleFrom(
                  foregroundColor: palette.ink,
                  minimumSize: const Size(double.infinity, AppSizes.button),
                  side: BorderSide(color: palette.ink, width: 1.5),
                  shape: const StadiumBorder(),
                ),
                child: loggingOut
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4))
                    : Text('Log out', style: AppTextStyles.button().copyWith(color: palette.ink)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 16, 0, 8),
        child: Text(text, style: AppTextStyles.eyebrow(color: context.palette.muted)),
      );
}

class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Material(
      color: palette.card,
      borderRadius: BorderRadius.circular(AppRadii.card),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            children[i],
            if (i < children.length - 1) Divider(height: 1, color: palette.line),
          ],
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, this.trailing, this.onTap});

  final String label;
  final String? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 54),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(child: Text(label, style: AppTextStyles.body(color: palette.ink))),
              if (trailing != null) Text(trailing!, style: AppTextStyles.body(size: 13, color: palette.muted)),
              if (onTap != null) Icon(Icons.chevron_right, color: palette.muted),
            ],
          ),
        ),
      ),
    );
  }
}
