import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/helpers/date_format.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/sky/ghost_finger.dart';
import '../../../../core/sky/sky_images.dart';
import '../../../../core/sky/sky_page.dart';
import '../../../../core/sky/sky_scene.dart';
import '../../../../core/sky/sky_theme.dart';
import '../../../../core/sky/sky_widgets.dart';
import '../../../../core/widgets/app_bottom_nav.dart';
import '../../../../core/widgets/app_image.dart';
import '../../../memories/domain/entities/memory.dart';
import '../../../memories/domain/repositories/memories_repository.dart';
import '../cubit/memory_search_cubit.dart';
import '../cubit/timeline_cubit.dart';
import '../widgets/memory_search_results.dart';

/// Timeline: "Fly through time". Memories hang in depth, newest nearest;
/// drag up or scroll to fly back through the years, tap a card to see it,
/// and use the year rail to jump. Loads 20 at a time as you fly
/// (`GET /memories?page=`).
///
/// The search box under the title searches memories by meaning
/// (`GET /memories/search`); while it has text, the results replace the
/// timeline. [startSearch] opens with the box focused (Home's search button).
class TimelineScreen extends StatelessWidget {
  const TimelineScreen({super.key, this.startSearch = false});

  final bool startSearch;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => TimelineCubit(getIt<MemoriesRepository>())..load()),
        BlocProvider(create: (_) => MemorySearchCubit(getIt<MemoriesRepository>())),
      ],
      child: _TimelineView(startSearch: startSearch),
    );
  }
}

class _Item {
  _Item.year(this.year, this.z)
      : memory = null,
        side = 0,
        wob = 0;
  _Item.memory(Memory this.memory, this.z, this.side, this.wob) : year = memory.memoryDate.year;

  final Memory? memory;
  final int year;
  final double z;
  final int side;
  final double wob;
}

class _Hit {
  _Hit(this.rect, this.memory);

  final Rect rect;
  final Memory memory;
}

class _TimelineView extends StatefulWidget {
  const _TimelineView({required this.startSearch});

  final bool startSearch;

  @override
  State<_TimelineView> createState() => _TimelineViewState();
}

class _TimelineViewState extends State<_TimelineView> {
  static const double _f = 360;

  final _sky = SkyController();
  final _images = SkyImages();
  final _searchText = TextEditingController();
  final _searchFocus = FocusNode();
  final _rand = math.Random(13);
  List<_Item> _items = [];
  final List<double> _wobs = [];
  int _builtCount = -1;
  double _maxZ = 0;

  double _cam = 0, _v = 0;
  double? _dragY, _dragCam;
  double _moved = 0;
  List<_Hit> _hits = [];
  Memory? _selected;
  int? _year;

  /// Search results are showing: the cards aren't drawn and can't be tapped.
  bool _searching = false;

  @override
  void initState() {
    super.initState();
    _sky.hints([
      GhostHint(GhostKind.drag, [() => _sky.at(195, 660), () => _sky.at(195, 330)], label: 'fly back'),
      GhostHint(GhostKind.tap, [() => _hits.isEmpty ? null : _hits.first.rect.center], label: 'open'),
    ]);
    _searchFocus.addListener(_onSearchFocus);
    if (widget.startSearch) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _searchFocus.requestFocus();
      });
    }
  }

  void _onSearchFocus() => setState(() {});

  @override
  void dispose() {
    _searchFocus.removeListener(_onSearchFocus);
    _searchText.dispose();
    _searchFocus.dispose();
    _images.dispose();
    _sky.dispose();
    super.dispose();
  }

  /// "Cancel": empty the box and bring the timeline back.
  void _cancelSearch() {
    _searchText.clear();
    _searchFocus.unfocus();
    context.read<MemorySearchCubit>().clear();
  }

  void _build(List<Memory> memories) {
    if (memories.length == _builtCount) return;
    _builtCount = memories.length;
    final items = <_Item>[];
    var z = 430.0;
    int? prev;
    for (var i = 0; i < memories.length; i++) {
      final m = memories[i];
      if (m.memoryDate.year != prev) {
        if (prev != null) {
          items.add(_Item.year(m.memoryDate.year, z + 60));
          z += 240;
        }
        prev = m.memoryDate.year;
      }
      // Keep each card's wobble the same as more pages load.
      while (_wobs.length <= i) {
        _wobs.add(_rand.nextDouble() * 6.3);
      }
      items.add(_Item.memory(m, z, i.isOdd ? 1 : -1, _wobs[i]));
      z += 230;
    }
    _items = items;
    _maxZ = math.max(0, z - 200);
    _year ??= memories.isEmpty ? null : memories.first.memoryDate.year;
  }

  List<int> get _years => {for (final it in _items) it.year}.toList();

  void _jump(int year) {
    final target = _items.firstWhere((it) => it.year == year && it.memory != null, orElse: () => _items.first);
    setState(() {
      _cam = math.max(-60, target.z - 420);
      _v = 0;
      _year = year;
      _selected = null;
    });
  }

  void _down(PointerDownEvent e) {
    _dragY = e.position.dy;
    _dragCam = _cam;
    _moved = 0;
    _v = 0;
  }

  void _move(PointerMoveEvent e) {
    if (_dragY == null) return;
    final dy = (_dragY! - e.position.dy) / _sky.s;
    _moved = math.max(_moved, dy.abs());
    final next = _dragCam! - dy * 2.2;
    _v = next - _cam;
    _cam = next;
  }

  void _up(PointerEvent e) {
    if (_dragY != null && _moved < 8 && e is PointerUpEvent) {
      final p = e.position;
      _Hit? hit;
      for (final h in _hits) {
        if (h.rect.contains(p)) {
          hit = h;
          break;
        }
      }
      if (hit != null) {
        _sky.burst(p, 18);
        setState(() => _selected = hit!.memory);
      } else if (_selected != null) {
        setState(() => _selected = null);
      }
    }
    _dragY = null;
  }

  void _signal(PointerSignalEvent e) {
    if (e is PointerScrollEvent) _v -= e.scrollDelta.dy * .15;
  }

  void _paint(Canvas canvas, Size size, SkyController sky) {
    final dt = sky.dt;
    final t = sky.t;
    final day = sky.day > .5;
    final u = sky.s;
    if (_dragY == null) {
      _cam += _v * dt;
      _v *= math.pow(.93, dt).toDouble();
    }
    // Fly back past the cam's start? Bounce; past the end? Load the next page.
    if (_cam <= -60 || _cam >= _maxZ) _v *= .5;
    _cam = _cam.clamp(-60, math.max(-60, _maxZ));
    if (_cam > _maxZ - 1200 && mounted) {
      final cubit = context.read<TimelineCubit>();
      if (cubit.state.hasMore && !cubit.state.loadingMore) cubit.loadMore();
    }
    sky.warp = math.min(.9, _v.abs() * .02);

    final cx = size.width / 2, cy = sky.ay(400);
    final accent = day ? Sky.dayStar : Sky.mint;
    if (_searching) {
      _hits = [];
      return;
    }
    canvas.drawLine(Offset(cx, cy), Offset(cx, size.height), Paint()..color = accent.withValues(alpha: .25));

    final visible = _items.where((it) => it.z - _cam > 30 && it.z - _cam < 2400).toList()..sort((a, b) => b.z.compareTo(a.z));
    final hits = <_Hit>[];
    int? nearestYear;
    for (final it in visible) {
      final d = it.z - _cam;
      final s = _f / d * u;
      final a = (math.min(1.0, math.max(0.0, (2400 - d) / 900)) * math.max(0.0, math.min(1.0, (d - 110) / 160)));
      if (a <= .01) continue;
      if (it.memory == null) {
        drawSkyText(canvas, '${it.year}', Offset(cx, cy + 40 * s + 50 * s), Sky.heading(size: math.max(1, 150 * s), color: accent, height: 1),
            alpha: a * .5);
        if (d < 700) nearestYear ??= it.year;
        continue;
      }
      final m = it.memory!;
      final w = 200 * s, h = 250 * s;
      final x = cx + it.side * 120 * s - w / 2, y = cy - h / 2 + math.sin(t + it.wob) * 4 * s;
      final rect = Rect.fromLTWH(x, y, w, h);
      final rr = RRect.fromRectAndRadius(rect, Radius.circular(16 * s));
      canvas.saveLayer(rect.inflate(2), Paint()..color = Color.fromRGBO(255, 255, 255, a));
      canvas.clipRRect(rr);
      final image = _images.image(m.coverImage);
      if (image != null) {
        drawCover(canvas, image, rect);
      } else {
        canvas.drawRect(rect, Paint()..color = day ? Sky.dayBgGlow : Sky.bgGlow);
        drawSkyText(canvas, '✦', rect.center, Sky.body2(size: math.max(1, 34 * s), color: accent), alpha: .6);
      }
      canvas.drawRect(
          rect,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: const [.5, 1],
              colors: const [Color(0x00060914), Color(0xD9060914)],
            ).createShader(rect));
      canvas.restore();
      canvas.drawRRect(
          rr,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(.5, 1.2 * s)
            ..color = (_selected?.id == m.id ? Sky.gold : (day ? Sky.dayStar : Sky.soft)).withValues(alpha: a * .8));
      if (s > .35 * u) {
        canvas.save();
        canvas.clipRect(rect);
        drawSkyText(canvas, AppDateFormat.fullDate(m.memoryDate).toUpperCase(), Offset(x + 12 * s, y + h - 34 * s),
            Sky.body2(size: 10 * s * 1.3, weight: FontWeight.w700, color: Sky.mint), align: TextAlign.left, alpha: a);
        drawSkyText(canvas, m.title, Offset(x + 12 * s, y + h - 14 * s),
            Sky.body2(size: 13 * s * 1.3, weight: FontWeight.w700, color: Sky.text), align: TextAlign.left, alpha: a, maxWidth: w - 24 * s);
        canvas.restore();
      }
      drawStar(canvas, cx + it.side * 120 * s - it.side * w / 2, cy, 1.5 * s + 1, a, day: sky.day);
      if (d < 1100 && a > .5) hits.add(_Hit(rect, m));
      if (d < 700) nearestYear ??= m.memoryDate.year;
    }
    _hits = hits.reversed.toList();
    if (nearestYear != null && nearestYear != _year) {
      final y = nearestYear;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _year = y);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    final search = context.watch<MemorySearchCubit>().state;
    _searching = search.active;
    return BlocBuilder<TimelineCubit, TimelineState>(
      builder: (context, state) {
        if (state.status == TimelineStatus.loaded) _build(state.memories);
        final count = state.memories.length;
        final years = _years;
        final searching = search.active;
        return SkyPage(
          controller: _sky,
          layers: [_paint],
          tab: AppTab.timeline,
          child: Stack(
            children: [
              Positioned.fill(
                child: Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: _down,
                  onPointerMove: _move,
                  onPointerUp: _up,
                  onPointerCancel: _up,
                  onPointerSignal: _signal,
                ),
              ),
              Positioned(
                left: 22,
                right: 70,
                top: 22,
                child: IgnorePointer(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        state.status == TimelineStatus.loaded
                            ? 'TIMELINE · $count${state.hasMore ? '+' : ''} ${count == 1 ? 'MEMORY' : 'MEMORIES'}'
                            : 'TIMELINE',
                        style: Sky.label(color: tokens.muted).copyWith(letterSpacing: 12 * .16),
                      ),
                      const SizedBox(height: 6),
                      const SkyHeading(before: 'Fly through ', accent: 'time', size: 40),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 22,
                right: 22,
                top: 100,
                bottom: searching ? skyNavSpace : null,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SkyField(
                      controller: _searchText,
                      focusNode: _searchFocus,
                      hint: 'Search your memories…',
                      keyboardType: TextInputType.text,
                      textInputAction: TextInputAction.search,
                      textCapitalization: TextCapitalization.sentences,
                      maxLength: MemorySearchCubit.maxLength,
                      autovalidate: false,
                      onChanged: (text) {
                        context.read<MemorySearchCubit>().type(text);
                        if (_selected != null) setState(() => _selected = null);
                      },
                      onSubmitted: (_) => context.read<MemorySearchCubit>().submit(),
                      suffix: Padding(
                        padding: const EdgeInsets.only(right: 14),
                        child: Center(
                          widthFactor: 1,
                          child: searching || _searchFocus.hasFocus
                              ? SkyLink(label: 'Cancel', onTap: _cancelSearch, size: 13)
                              : ExcludeSemantics(child: SkyIconView(SkyIcon.search, color: tokens.muted, size: 20)),
                        ),
                      ),
                    ),
                    if (searching) ...[
                      const SizedBox(height: 10),
                      SearchYearChips(
                        years: (state.years.toList()..sort((a, b) => b.compareTo(a))).take(8).toList(),
                        selected: search.year,
                        onSelect: context.read<MemorySearchCubit>().setYear,
                      ),
                      Expanded(
                        child: MemorySearchResults(
                          state: search,
                          onRetry: context.read<MemorySearchCubit>().retry,
                          onOpen: (hit) => context.push(AppRoutes.memoryDetailsPath(hit.memory.id)),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (years.length > 1 && !searching)
                Positioned(
                  right: 10,
                  top: 170,
                  bottom: 120,
                  width: 56,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (final y in years.take(8))
                        Semantics(
                          button: true,
                          selected: y == _year,
                          label: 'Jump to $y',
                          excludeSemantics: true,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => _jump(y),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                              child: Text(
                                '$y',
                                style: Sky.body2(size: 12, weight: FontWeight.w700, color: y == _year ? tokens.accent : Sky.dayMuted).copyWith(
                                  shadows: y == _year && !tokens.day ? const [Shadow(color: Sky.glow, blurRadius: 12)] : null,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              if (!searching && state.status == TimelineStatus.loading) const Center(child: SkyLoader()),
              if (state.status == TimelineStatus.failure)
                Positioned(
                  left: 24,
                  right: 24,
                  bottom: skyNavSpace + 30,
                  child: SkyMessage(
                    title: "Your timeline didn't load",
                    message: state.error?.message ?? 'Something went wrong.',
                    action: 'Try again',
                    onAction: () => context.read<TimelineCubit>().load(),
                  ),
                ),
              if (!searching && state.status == TimelineStatus.comingSoon)
                const Positioned(
                  left: 24,
                  right: 24,
                  bottom: skyNavSpace + 30,
                  child: SkyMessage(
                    title: 'Memories are coming soon',
                    message: 'Your timeline will fill up here as soon as saving memories is ready.',
                  ),
                ),
              if (!searching && state.status == TimelineStatus.loaded && count == 0)
                Positioned(
                  left: 24,
                  right: 24,
                  bottom: skyNavSpace + 30,
                  child: SkyMessage(
                    title: 'No memories yet',
                    message: 'Your first memory starts the timeline.',
                    action: 'Add a memory',
                    onAction: () => context.push(AppRoutes.createMemory),
                  ),
                ),
              if (!searching && _selected != null)
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 100,
                  child: Rise(
                    key: ValueKey(_selected!.id),
                    child: GlassCard(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: SizedBox(
                              width: 72,
                              height: 72,
                              child: _selected!.coverImage == null
                                  ? ColoredBox(color: tokens.accent.withValues(alpha: .12))
                                  : AppImage(_selected!.coverImage!, width: 72, height: 72),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(AppDateFormat.fullDate(_selected!.memoryDate).toUpperCase(),
                                    style: Sky.label(color: tokens.accent).copyWith(fontSize: 11)),
                                const SizedBox(height: 2),
                                Text(_selected!.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: Sky.body2(size: 16, weight: FontWeight.w700, color: tokens.fg)),
                                if (_selected!.placeName != null)
                                  Text(_selected!.placeName!, style: Sky.body2(size: 13, color: tokens.muted)),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          GhostButton(
                            label: 'Open',
                            height: 40,
                            onPressed: () => context.push(AppRoutes.memoryDetailsPath(_selected!.id)),
                          ),
                        ],
                      ),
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
