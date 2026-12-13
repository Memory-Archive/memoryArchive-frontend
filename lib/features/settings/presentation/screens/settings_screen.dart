import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/preferences/theme_controller.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/security/app_lock_service.dart';
import '../../../../core/sky/sky_page.dart';
import '../../../../core/sky/sky_scene.dart';
import '../../../../core/sky/sky_theme.dart';
import '../../../../core/sky/sky_widgets.dart';
import '../cubit/settings_cubit.dart';
import '../widgets/change_password_sheet.dart';

/// Settings: turn the sky between Night and Day (the moon becomes a sun),
/// app lock, account, change password and Log out (every star falls).
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _sky = SkyController();
  final _theme = getIt<ThemeController>();
  final _lock = getIt<AppLockService>();
  double _sun = -1;
  bool _out = false;

  @override
  void dispose() {
    _sky.dispose();
    super.dispose();
  }

  bool _isDay(BuildContext context) => SkyTokens.of(context).day;

  void _toggle(bool day) {
    HapticFeedback.selectionClick();
    _theme.setMode(day ? ThemeMode.dark : ThemeMode.light);
    final size = _sky.size;
    _sky.burst(Offset(size.width - 60 * _sky.s, _sky.at(0, 330).dy), 30, speed: 4);
  }

  Future<void> _logout() async {
    if (_out) return;
    HapticFeedback.heavyImpact();
    setState(() => _out = true);
    _sky.startFall();
    final w = _sky.size.width;
    for (var i = 0; i < 40; i++) {
      Future.delayed(Duration(milliseconds: i * 25), () {
        if (mounted) _sky.particles.add(SkyParticle(_sky.rnd() * w, -10, 0, 4 + _sky.rnd() * 4, g: .2)..life = 1);
      });
    }
    await Future<void>.delayed(const Duration(milliseconds: 1600));
    if (!mounted) return;
    // The router opens Log in by itself once the session is cleared.
    await context.read<SettingsCubit>().logout();
  }

  void _paint(Canvas canvas, Size size, SkyController sky) {
    final target = sky.dayTarget;
    if (_sun < 0) _sun = target;
    _sun += (target - _sun) * .05 * sky.dt;
    final u = sky.s;
    final c = Offset(size.width - 90 * u, sky.at(0, 220 - _sun * 40).dy);
    final sunny = _sun > .5;
    final glow = Rect.fromCircle(center: c, radius: 110 * u);
    canvas.drawRect(
        glow,
        Paint()
          ..shader = RadialGradient(
            colors: sunny
                ? const [Color.fromRGBO(255, 230, 160, .95), Color.fromRGBO(255, 200, 120, .45), Color.fromRGBO(0, 0, 0, 0)]
                : const [Color.fromRGBO(220, 255, 240, .9), Color.fromRGBO(110, 240, 194, .25), Color.fromRGBO(0, 0, 0, 0)],
            stops: const [0, .25, 1],
          ).createShader(glow));
    canvas.drawCircle(c, 26 * u, Paint()..color = sunny ? Sky.goldSoft : const Color(0xFFE8FFF6));
    if (!sunny) {
      final shade = Color.lerp(Sky.bgMid, Sky.dayBgMid, sky.day)!;
      canvas.drawCircle(c + Offset(12 * (1 - _sun * 2) * u, -6 * u), 23 * u, Paint()..color = shade);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    final day = _isDay(context);
    return SkyPage(
      controller: _sky,
      layers: [_paint],
      child: Stack(
        children: [
          Positioned.fill(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(22, 22, 22, 120),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: GhostButton.round(
                    symbol: '←',
                    tooltip: 'Back',
                    onPressed: () => context.canPop() ? context.pop() : context.go(AppRoutes.profile),
                  ),
                ),
                const SizedBox(height: 16),
                Text('Settings', style: Sky.heading(size: 36, color: tokens.fg)),
                const SizedBox(height: 150),
                _ModeRow(day: day, onTap: () => _toggle(day)),
                const SizedBox(height: 10),
                ListenableBuilder(
                  listenable: _lock,
                  builder: (context, _) => Column(
                    children: [
                      _SettingRow(
                        icon: Icons.lock_outline_rounded,
                        title: 'App lock',
                        subtitle: _lock.isEnabled ? 'PIN · on' : 'Off · ask for a PIN when the app opens',
                        trailing: _Pill(on: _lock.isEnabled),
                        semanticsToggled: _lock.isEnabled,
                        onTap: () => _lock.isEnabled ? _lock.disable() : context.push(AppRoutes.appLock),
                      ),
                      if (_lock.isEnabled) ...[
                        const SizedBox(height: 10),
                        _SettingRow(symbol: '✳', title: 'Change PIN', subtitle: 'Light four new stars', onTap: () => context.push(AppRoutes.appLock)),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                _SettingRow(symbol: '✎', title: 'Account', subtitle: 'Name, username and bio', onTap: () => context.push(AppRoutes.editProfile)),
                const SizedBox(height: 10),
                _SettingRow(symbol: '⚿', title: 'Change password', subtitle: 'Keep your sky yours', onTap: () => showChangePasswordSheet(context)),
                const SizedBox(height: 10),
                _SettingRow(
                  icon: Icons.devices_rounded,
                  title: 'Devices',
                  subtitle: "Where you're logged in · sign out other devices",
                  onTap: () => context.push(AppRoutes.devices),
                ),
                const SizedBox(height: 22),
                Center(
                  child: Text('${AppStrings.appName} · version ${AppStrings.appVersion}', style: Sky.body2(size: 12, color: tokens.muted)),
                ),
              ],
            ),
          ),
          if (!_out)
            Positioned(
              left: 22,
              right: 22,
              bottom: 40,
              child: BlocBuilder<SettingsCubit, bool>(
                builder: (context, loggingOut) => GhostButton(
                  label: 'Log out',
                  expand: true,
                  height: 54,
                  fontSize: 16,
                  color: const Color(0xFFFF8F8F),
                  borderColor: const Color.fromRGBO(255, 140, 140, .5),
                  onPressed: loggingOut ? null : _logout,
                ),
              ),
            ),
          if (_out)
            Positioned.fill(
              child: Rise(
                delay: const Duration(milliseconds: 600),
                child: ColoredBox(
                  color: const Color.fromRGBO(6, 9, 20, .7),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SkyHeading(before: 'Your sky is safe.\n', accent: 'See you soon.', size: 34, align: TextAlign.center),
                        const SizedBox(height: 16),
                        SizedBox(width: 220, child: SkyButton(label: 'Logging out…', loading: true, onPressed: null)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ModeRow extends StatelessWidget {
  const _ModeRow({required this.day, required this.onTap});

  final bool day;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _SettingRow(
      symbol: day ? '☀' : '☾',
      title: day ? 'Day sky' : 'Night sky',
      subtitle: 'Tap to turn the sky',
      trailing: _Pill(on: day),
      semanticsToggled: day,
      onTap: onTap,
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.on});

  final bool on;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 600),
      width: 52,
      height: 30,
      decoration: BoxDecoration(
        color: on
            ? Sky.dayAccent
            : SkyTokens.of(context).day
                ? const Color.fromRGBO(18, 32, 28, .16)
                : const Color.fromRGBO(255, 255, 255, .18),
        borderRadius: BorderRadius.circular(999),
      ),
      child: AnimatedAlign(
        duration: const Duration(milliseconds: 400),
        curve: const Cubic(.3, 1.4, .5, 1),
        alignment: on ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.all(3),
          width: 24,
          height: 24,
          decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
        ),
      ),
    );
  }
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({required this.title, required this.subtitle, required this.onTap, this.symbol, this.icon, this.trailing, this.semanticsToggled});

  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final String? symbol;
  final IconData? icon;
  final Widget? trailing;
  final bool? semanticsToggled;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return Semantics(
      button: true,
      toggled: semanticsToggled,
      child: GlassCard(
        onTap: onTap,
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            SizedBox(
              width: 24,
              child: icon != null
                  ? Icon(icon, size: 20, color: tokens.fg)
                  : Text(symbol ?? '', textAlign: TextAlign.center, style: Sky.body2(size: 21, color: tokens.fg)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Sky.body2(size: 16, weight: FontWeight.w700, color: tokens.fg)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: Sky.body2(size: 13, color: tokens.muted)),
                ],
              ),
            ),
            const SizedBox(width: 10),
            trailing ?? Text('→', style: Sky.body2(size: 16, color: tokens.fg)),
          ],
        ),
      ),
    );
  }
}
