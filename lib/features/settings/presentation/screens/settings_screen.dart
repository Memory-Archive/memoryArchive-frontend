import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/preferences/privacy_preferences.dart';
import '../../../../core/preferences/theme_controller.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/security/app_lock_service.dart';
import '../../../../core/security/biometric_auth.dart';
import '../../../../core/sky/sky_page.dart';
import '../../../../core/sky/sky_scene.dart';
import '../../../../core/sky/sky_theme.dart';
import '../../../../core/sky/sky_widgets.dart';
import '../cubit/settings_cubit.dart';
import '../widgets/change_password_sheet.dart';
import '../widgets/delete_account_sheet.dart';

/// Settings: turn the sky between Night and Day (the moon becomes a sun),
/// app lock (PIN, plus fingerprint / face), privacy, account, change
/// password and Log out (every star falls).
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _sky = SkyController();
  final _theme = getIt<ThemeController>();
  final _lock = getIt<AppLockService>();
  final _privacy = getIt<PrivacyPreferences>();
  double _sun = -1;
  bool _out = false;

  /// Null until the phone has been asked.
  BiometricSupport? _biometricSupport;
  bool _biometricBusy = false;

  @override
  void initState() {
    super.initState();
    _checkBiometrics();
  }

  Future<void> _checkBiometrics() async {
    final support = await _lock.biometricSupport();
    if (mounted) setState(() => _biometricSupport = support);
  }

  /// Why the fingerprint / face row can't be used, or null if it can.
  String? get _biometricBlockedReason {
    if (!_lock.isEnabled) return 'Turn on App lock first';
    return switch (_biometricSupport) {
      null => 'Checking this phone…',
      BiometricSupport.available => null,
      BiometricSupport.notEnrolled => "Add a fingerprint or face in your phone's settings first",
      BiometricSupport.unsupported => "This device doesn't support fingerprint or face unlock",
    };
  }

  Future<void> _toggleBiometrics() async {
    if (_biometricBusy || _biometricBlockedReason != null) return;
    final turnOn = !_lock.isBiometricEnabled;
    setState(() => _biometricBusy = true);
    final now = await _lock.setBiometricEnabled(turnOn);
    if (!mounted) return;
    setState(() => _biometricBusy = false);
    if (turnOn && !now) {
      showSkyToast(context, "Fingerprint / face wasn't confirmed, so it's still off.");
      _checkBiometrics(); // something may have changed on the phone
    } else {
      showSkyToast(context, now ? 'Fingerprint / face unlock is on.' : 'Fingerprint / face unlock is off.');
    }
  }

  Future<void> _chooseVisibility() async {
    final tokens = SkyTokens.of(context);
    final current = _privacy.defaultVisibility;
    final choice = await showModalBottomSheet<MemoryVisibility>(
      context: context,
      backgroundColor: tokens.day ? Colors.white : const Color(0xF20D161E),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
                child: Text('Who sees your new memories?', style: Sky.body2(size: 16, weight: FontWeight.w700, color: tokens.fg)),
              ),
              for (final v in MemoryVisibility.values) ...[
                GlassRow(
                  leading: v == current ? '●' : '○',
                  leadingColor: tokens.accent,
                  title: v.label,
                  subtitle: v.description,
                  onTap: () => Navigator.of(sheet).pop(v),
                ),
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
      ),
    );
    if (choice != null) await _privacy.setDefaultVisibility(choice);
  }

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
                        subtitle: !_lock.isEnabled
                            ? 'Off · ask for a PIN when the app opens'
                            : (_lock.isBiometricEnabled ? 'PIN + fingerprint / face · on' : 'PIN · on'),
                        trailing: _Pill(on: _lock.isEnabled),
                        semanticsToggled: _lock.isEnabled,
                        onTap: () => _lock.isEnabled ? _lock.disable() : context.push(AppRoutes.appLock),
                      ),
                      if (_lock.isEnabled) ...[
                        const SizedBox(height: 10),
                        _SettingRow(symbol: '✳', title: 'Change PIN', subtitle: 'Light four new stars', onTap: () => context.push(AppRoutes.appLock)),
                      ],
                      const SizedBox(height: 10),
                      Builder(builder: (context) {
                        final blocked = _biometricBlockedReason;
                        final on = _lock.isBiometricEnabled;
                        return _SettingRow(
                          icon: Icons.fingerprint_rounded,
                          title: 'Use fingerprint / face',
                          subtitle: blocked ?? (on ? 'On · your PIN still works' : 'Unlock without typing your PIN'),
                          trailing: _biometricBusy
                              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                              : _Pill(on: on),
                          semanticsToggled: on,
                          enabled: blocked == null,
                          onTap: _toggleBiometrics,
                        );
                      }),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 10),
                  child: Text('PRIVACY', style: Sky.label(color: tokens.muted).copyWith(letterSpacing: 12 * .16)),
                ),
                ListenableBuilder(
                  listenable: _privacy,
                  builder: (context, _) => _SettingRow(
                    icon: _privacy.defaultVisibility == MemoryVisibility.private ? Icons.lock_person_outlined : Icons.group_outlined,
                    title: 'Default visibility for new memories',
                    subtitle: '${_privacy.defaultVisibility.label} · ${_privacy.defaultVisibility.description}',
                    onTap: _chooseVisibility,
                  ),
                ),
                const SizedBox(height: 22),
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
                const SizedBox(height: 10),
                _SettingRow(
                  icon: Icons.delete_outline_rounded,
                  title: 'Delete account',
                  subtitle: 'Delete your account and everything in it',
                  onTap: () => showDeleteAccountSheet(context),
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
  const _SettingRow({
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.symbol,
    this.icon,
    this.trailing,
    this.semanticsToggled,
    this.enabled = true,
  });

  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final String? symbol;
  final IconData? icon;
  final Widget? trailing;
  final bool? semanticsToggled;

  /// False: dimmed and not tappable; [subtitle] should say why.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    final card = Semantics(
      button: true,
      enabled: enabled,
      toggled: semanticsToggled,
      child: GlassCard(
        onTap: enabled ? onTap : null,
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
    return enabled ? card : Opacity(opacity: .5, child: card);
  }
}
