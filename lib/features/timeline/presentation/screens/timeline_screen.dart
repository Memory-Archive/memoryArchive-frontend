import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/helpers/date_format.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/themes/app_palette.dart';
import '../../../../core/themes/app_spacing.dart';
import '../../../../core/themes/app_text_styles.dart';
import '../../../../core/widgets/app_bottom_nav.dart';
import '../../../../core/widgets/photo_views.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../memories/domain/entities/memory.dart';
import '../../../memories/domain/repositories/memories_repository.dart';
import '../cubit/timeline_cubit.dart';

/// Timeline: every memory grouped by month, newest first, with year chips
/// to jump. Loads 20 at a time as you scroll (`GET /memories?page=`).
class TimelineScreen extends StatelessWidget {
  const TimelineScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => TimelineCubit(getIt<MemoriesRepository>())..load(),
      child: const _TimelineView(),
    );
  }
}

class _TimelineView extends StatefulWidget {
  const _TimelineView();

  @override
  State<_TimelineView> createState() => _TimelineViewState();
}

class _TimelineViewState extends State<_TimelineView> {
  final _scroll = ScrollController();
  final Map<int, GlobalKey> _yearKeys = {};

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 400) {
        context.read<TimelineCubit>().loadMore();
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _jumpTo(int year) {
    final target = _yearKeys[year]?.currentContext;
    if (target != null) {
      Scrollable.ensureVisible(target, duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: BlocBuilder<TimelineCubit, TimelineState>(
          builder: (context, state) {
            final cubit = context.read<TimelineCubit>();
            return RefreshIndicator(
              onRefresh: cubit.load,
              child: ListView(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                children: [
                  Text('Timeline', style: AppTextStyles.display(size: 30, color: palette.ink)),
                  AppGap.h12,
                  ..._content(context, state),
                ],
              ),
            );
          },
        ),
      ),
      bottomNavigationBar: const AppBottomNav(current: AppTab.timeline),
    );
  }

  List<Widget> _content(BuildContext context, TimelineState state) {
    final palette = context.palette;
    switch (state.status) {
      case TimelineStatus.loading:
        return const [AppLoader()];
      case TimelineStatus.comingSoon:
        return const [ComingSoonNote(message: AppStrings.comingSoonServer)];
      case TimelineStatus.failure:
        return [
          ErrorState(
            message: state.error?.message ?? AppStrings.genericError,
            onRetry: context.read<TimelineCubit>().load,
          ),
        ];
      case TimelineStatus.loaded:
        if (state.memories.isEmpty) {
          return [
            EmptyState(
              icon: Icons.photo_library_outlined,
              title: 'No memories yet',
              message: 'Tap + to save your first memory.',
              actionLabel: 'Add a memory',
              onAction: () => context.push(AppRoutes.createMemory),
            ),
          ];
        }
        final years = state.years;
        final firstMonthOfYear = <int>{};
        return [
          if (years.length > 1) ...[
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final year in years)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(
                        label: Text('$year'),
                        onPressed: () => _jumpTo(year),
                        backgroundColor: palette.card,
                        side: BorderSide(color: palette.line),
                        shape: const StadiumBorder(),
                      ),
                    ),
                ],
              ),
            ),
            AppGap.h12,
          ],
          for (final month in state.months) ...[
            Padding(
              key: firstMonthOfYear.add(month.year)
                  ? _yearKeys.putIfAbsent(month.year, GlobalKey.new)
                  : null,
              padding: const EdgeInsets.only(top: 12, bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Text(
                      '${AppDateFormat.monthName(month.month)} ${month.year}',
                      style: AppTextStyles.display(size: 20, color: palette.ink),
                    ),
                  ),
                  Text(
                    month.memories.length == 1 ? '1 memory' : '${month.memories.length} memories',
                    style: AppTextStyles.body(size: 12, color: palette.muted),
                  ),
                ],
              ),
            ),
            for (final memory in month.memories) ...[
              _TimelineRow(memory: memory),
              AppGap.h10,
            ],
          ],
          if (state.loadingMore) const AppLoader(),
        ];
    }
  }
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({required this.memory});

  final Memory memory;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final details = memory.photoCount > 0
        ? (memory.photoCount == 1 ? '1 photo' : '${memory.photoCount} photos')
        : (memory.hasNote ? 'Note only' : null);
    return Material(
      color: palette.card,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(AppRoutes.memoryDetailsPath(memory.id)),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              CoverPhoto(memory.coverImage, width: 72, height: 72, label: memory.title),
              AppGap.w12,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      memory.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.body(size: 16, weight: FontWeight.w700, color: palette.ink),
                    ),
                    AppGap.h4,
                    Text(
                      [AppDateFormat.dayMonth(memory.memoryDate), if (memory.placeName != null) memory.placeName!].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.body(size: 13, color: palette.muted),
                    ),
                    if (details != null) ...[
                      AppGap.h4,
                      Text(details, style: AppTextStyles.body(size: 12, color: palette.muted)),
                    ],
                  ],
                ),
              ),
              if (memory.isFavourite) Icon(Icons.star_rounded, size: 18, color: palette.accent),
            ],
          ),
        ),
      ),
    );
  }
}
