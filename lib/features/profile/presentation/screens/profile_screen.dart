import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/helpers/date_format.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/session/session_manager.dart';
import '../../../../core/sky/ghost_finger.dart';
import '../../../../core/sky/sky_page.dart';
import '../../../../core/sky/sky_scene.dart';
import '../../../../core/sky/sky_theme.dart';
import '../../../../core/sky/sky_widgets.dart';
import '../../../../core/widgets/app_bottom_nav.dart';
import '../../../memories/data/local/memory_drafts_store.dart';
import '../../../memories/domain/entities/memory.dart';
import '../../../memories/domain/repositories/memories_repository.dart';
import '../../../places/domain/repositories/places_repository.dart';
import '../../domain/repositories/profile_repository.dart';
import '../cubit/profile_cubit.dart';

/// Profile: "Your galaxy". Every memory is a star on a spiral galaxy that
/// spins (drag to turn it); favourites have gold rings. Tap a star to peek
/// at a memory. Initials in the middle, name, and counters that count up:
/// memories · places · years. Then Favourites, Drafts and Edit profile.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ProfileCubit(
        getIt<ProfileRepository>(),
        getIt<MemoriesRepository>(),
        getIt<PlacesRepository>(),
        getIt<SessionManager>().user,
      )..load(),
      child: const _ProfileView(),
    );
  }
}

class _G {
  _G(this.r, this.a, this.s, this.born);

  final double r, a, s;
  final int born;
  bool fav = false;
  Memory? memory;
  Offset p = Offset.zero;
  bool back = false;
}

class _ProfileView extends StatefulWidget {
  const _ProfileView();

  @override
  State<_ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends State<_ProfileView> {
  final _sky = SkyController();
  final _clock = Stopwatch()..start();
  final _rnd = math.Random(7);
  late final List<_G> _g;
  late final List<(double, double)> _dust;
  double _rot = 0, _vr = .003;
  double? _lx;
  Offset? _down;
  Memory? _peek;
  bool _peekFav = false;
  int _peekKey = 0;
  int _starCount = 0;

  static const double _cy = 185;

  @override
  void initState() {
    super.initState();
    _g = [
      for (var i = 0; i < 128; i++)
        () {
          final r = 50 + (i / 128) * 112 + _rnd.nextDouble() * 10;
          return _G(r, (i % 4) * 1.571 + r * .04 + (_rnd.nextDouble() - .5) * .35, 1 + _rnd.nextDouble() * 1.4, i * 18);
        }(),
    ];
    _dust = [
      for (var i = 0; i < 400; i++)
        () {
          final r = 44 + math.pow(_rnd.nextDouble(), .6).toDouble() * 125;
          return (r.toDouble(), (i % 4) * 1.571 + r * .04 + (_rnd.nextDouble() - .5) * .8);
        }(),
    ];
    _sky.hints([
      GhostHint(GhostKind.drag, [() => _sky.at(110, _cy), () => _sky.at(290, _cy)], label: 'spin'),
      GhostHint(GhostKind.tap, [() => _visible.length > 38 ? _visible[38].p : null], label: 'peek', when: () => _starCount > 0),
    ], max: 5);
  }

  List<_G> get _visible => _g.take(_starCount).toList();

  @override
  void dispose() {
    _sky.dispose();
    super.dispose();
  }

  /// One star for each memory (up to 128); the first stars carry the
  /// memories the profile loaded, so tapping them peeks at a real one.
  void _assign(ProfileState state) {
    final count = state.memoryCount ?? state.memories.length;
    _starCount = math.min(128, count);
    for (var i = 0; i < _g.length; i++) {
      final m = state.memories.isEmpty ? null : state.memories[i % state.memories.length];
      _g[i].memory = i < state.memories.length ? m : null;
      _g[i].fav = _g[i].memory?.isFavourite ?? false;
    }
  }

  void _tap(Offset p) {
    _G? best;
    var bd = 22.0;
    for (final g in _visible) {
      final d = (g.p - p).distance;
      if (d < bd) {
        bd = d;
        best = g;
      }
    }
    if (best == null) return;
    _sky.burst(best.p, 16, speed: 2.5, color: best.fav ? Sky.gold : null);
    HapticFeedback.selectionClick();
    setState(() {
      _peek = best!.memory;
      _peekFav = best.fav;
      _peekKey++;
    });
  }

  void _paint(Canvas canvas, Size size, SkyController sky) {
    final dt = sky.dt, u = sky.s;
    final day = sky.day > .5;
    final el = _clock.elapsedMilliseconds;
    _rot += _vr * dt;
    if (_lx == null) _vr += (.003 - _vr) * .02 * dt;
    final c = Offset(size.width / 2, sky.at(0, _cy).dy);

    canvas.drawOval(
        Rect.fromCenter(center: c, width: 350 * u, height: 190 * u),
        Paint()
          ..shader = RadialGradient(colors: [(day ? Sky.dayStar : Sky.soft).withValues(alpha: .3), (day ? Sky.dayStar : Sky.soft).withValues(alpha: 0)])
              .createShader(Rect.fromCenter(center: c, width: 350 * u, height: 190 * u)));
    canvas.drawCircle(
        c,
        80 * u,
        Paint()
          ..shader = RadialGradient(colors: const [Color(0x80DCFFF0), Color(0x006EF0C2)], stops: const [.25, 1])
              .createShader(Rect.fromCircle(center: c, radius: 80 * u)));
    final dustPaint = Paint()..color = (day ? Sky.dayStar : Sky.soft).withValues(alpha: .25);
    for (final (r, a0) in _dust) {
      final a = a0 + _rot * (1.8 - r / 160);
      canvas.drawRect(Rect.fromLTWH(c.dx + math.cos(a) * r * u, c.dy + math.sin(a) * r * .5 * u, 1, 1), dustPaint);
    }
    final gold = Paint()
      ..style = PaintingStyle.stroke
      ..color = Sky.goldSoft.withValues(alpha: .7);
    for (final g in _visible) {
      if (el < g.born) continue;
      final a = g.a + _rot * (1.8 - g.r / 160);
      g.p = Offset(c.dx + math.cos(a) * g.r * u, c.dy + math.sin(a) * g.r * .5 * u);
      g.back = math.sin(a) < 0;
      final pop = math.min(1.0, (el - g.born) / 300);
      if (pop < 1 && pop > .9 && sky.rnd() < .3) sky.burst(g.p, 3, speed: 1);
      drawStar(canvas, g.p.dx, g.p.dy, (g.fav ? 2.6 : g.s) * pop, (g.fav ? 1 : .75) * (g.back ? .7 : 1), day: sky.day);
      if (g.fav) canvas.drawCircle(g.p, 6, gold);
    }
  }

  int _countUp(int? target) {
    if (target == null) return 0;
    final k = math.min(1.0, _clock.elapsedMilliseconds / 2300);
    final e = k < .5 ? 4 * k * k * k : 1 - math.pow(-2 * k + 2, 3).toDouble() / 2;
    return (target * e).round();
  }

  static String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, math.min(2, parts.first.length)).toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    final drafts = getIt<MemoryDraftsStore>();
    final size = MediaQuery.sizeOf(context);
    final top = MediaQuery.paddingOf(context).top;
    double y(double design) => size.height * design / Sky.designHeight - top;

    return BlocConsumer<ProfileCubit, ProfileState>(
      listenWhen: (a, b) => a.memories != b.memories || a.memoryCount != b.memoryCount,
      listener: (context, state) {
        _assign(state);
        if (!state.loading) _clock.reset();
      },
      builder: (context, state) {
        if (_starCount == 0 && !state.loading) _assign(state);
        final user = state.user;
        final bio = user?.bio;
        return SkyPage(
          controller: _sky,
          layers: [_paint],
          onTick: (_) {
            if (_clock.elapsedMilliseconds < 2500 && !state.loading) setState(() {});
          },
          tab: AppTab.profile,
          child: Stack(
            children: [
              Positioned.fill(
                child: Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (e) {
                    _lx = e.position.dx;
                    _down = e.position;
                  },
                  onPointerMove: (e) {
                    final lx = _lx;
                    if (lx == null) return;
                    _vr = (e.position.dx - lx) * .003;
                    _lx = e.position.dx;
                  },
                  onPointerUp: (e) {
                    if (_down != null && (e.position - _down!).distance < 6) _tap(e.position);
                    _down = null;
                    _lx = null;
                  },
                  onPointerCancel: (_) => _lx = null,
                ),
              ),
              Positioned(
                left: 22,
                right: 22,
                top: 22,
                child: Row(
                  children: [
                    Text('YOUR GALAXY', style: Sky.label(color: tokens.muted).copyWith(letterSpacing: 12 * .16)),
                    const Spacer(),
                    GhostButton.round(symbol: '⚙', tooltip: 'Settings', onPressed: () => context.push(AppRoutes.settings)),
                  ],
                ),
              ),
              if (_peek != null || _peekKey > 0)
                Positioned(
                  left: 0,
                  right: 0,
                  top: 70,
                  child: Center(
                    child: Rise(
                      key: ValueKey(_peekKey),
                      child: GestureDetector(
                        onTap: _peek == null ? null : () => context.push(AppRoutes.memoryDetailsPath(_peek!.id)),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(999),
                            color: tokens.day ? const Color(0xF2FFFFFF) : const Color(0xE60D161E),
                            border: Border.all(color: _peekFav ? Sky.goldSoft : tokens.accent.withValues(alpha: .4)),
                          ),
                          child: Text(
                            _peek == null
                                ? '✦ A star in your galaxy'
                                : '${_peekFav ? '★' : '✦'} ${_peek!.title} · ${AppDateFormat.shortMonthYear(_peek!.memoryDate)}  →',
                            style: Sky.body2(size: 13, color: tokens.fg),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              Positioned(
                left: size.width / 2 - 34,
                top: y(151),
                child: Semantics(
                  button: true,
                  label: 'Your profile picture. Edit profile',
                  excludeSemantics: true,
                  child: GestureDetector(
                    onTap: () async {
                      await context.push(AppRoutes.editProfile);
                      if (context.mounted) context.read<ProfileCubit>().load();
                    },
                    child: Container(
                      width: 68,
                      height: 68,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: tokens.day ? Colors.white : const Color(0xFF0B1220),
                        border: Border.all(color: tokens.accent, width: 2),
                        boxShadow: [
                          BoxShadow(color: tokens.accent.withValues(alpha: .08), spreadRadius: 6),
                          BoxShadow(color: tokens.accent.withValues(alpha: .45), blurRadius: 36),
                        ],
                      ),
                      child: Text(_initials(user?.nameToShow ?? ''), style: Sky.heading(size: 26, color: tokens.accent)),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 22,
                right: 22,
                top: y(318),
                bottom: skyNavSpace,
                child: RefreshIndicator(
                  onRefresh: context.read<ProfileCubit>().load,
                  child: ListView(
                    padding: const EdgeInsets.only(bottom: 16),
                    children: [
                      Text(user?.nameToShow ?? '', textAlign: TextAlign.center, style: Sky.heading(size: 40, color: tokens.fg)),
                      const SizedBox(height: 6),
                      Text(
                        [if (user != null) '@${user.username}', if (bio != null && bio.isNotEmpty) bio].join(' · '),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Sky.body2(size: 14, color: tokens.muted),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(child: _Stat(value: state.memoryCount, shown: _countUp(state.memoryCount), label: 'memories', loading: state.loading)),
                          const SizedBox(width: 10),
                          Expanded(child: _Stat(value: state.placeCount, shown: _countUp(state.placeCount), label: 'places', loading: state.loading)),
                          const SizedBox(width: 10),
                          Expanded(child: _Stat(value: state.years, shown: _countUp(state.years), label: 'years', loading: state.loading)),
                        ],
                      ),
                      const SizedBox(height: 14),
                      GlassRow(
                        leading: '★',
                        leadingColor: Sky.goldSoft,
                        title: 'Favourites',
                        trailing: Text('→', style: Sky.body2(color: tokens.muted)),
                        onTap: () => context.push(AppRoutes.favourites),
                      ),
                      const SizedBox(height: 8),
                      ListenableBuilder(
                        listenable: drafts,
                        builder: (context, _) => GlassRow(
                          leading: '✧',
                          leadingColor: tokens.muted,
                          title: 'Drafts',
                          trailing: Text(drafts.count == 0 ? '→' : '${drafts.count} →', style: Sky.body2(color: tokens.muted)),
                          onTap: () => context.push(AppRoutes.drafts),
                        ),
                      ),
                      const SizedBox(height: 8),
                      GlassRow(
                        leading: '✎',
                        leadingColor: tokens.muted,
                        title: 'Edit profile',
                        trailing: Text('→', style: Sky.body2(color: tokens.muted)),
                        onTap: () async {
                          await context.push(AppRoutes.editProfile);
                          if (context.mounted) context.read<ProfileCubit>().load();
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.shown, required this.label, required this.loading});

  final int? value;
  final int shown;
  final String label;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return GlassCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          Text(loading ? '…' : (value == null ? '–' : '$shown'), style: Sky.heading(size: 30, color: tokens.accent)),
          const SizedBox(height: 4),
          Text(label, style: Sky.body2(size: 12, color: tokens.muted)),
        ],
      ),
    );
  }
}
