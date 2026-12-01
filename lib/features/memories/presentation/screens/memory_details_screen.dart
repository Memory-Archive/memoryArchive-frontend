import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/helpers/date_format.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/themes/app_colors.dart';
import '../../../../core/themes/app_palette.dart';
import '../../../../core/themes/app_spacing.dart';
import '../../../../core/themes/app_text_styles.dart';
import '../../../../core/widgets/accent_title.dart';
import '../../../../core/widgets/circle_icon_button.dart';
import '../../../../core/widgets/photo_views.dart';
import '../../../../core/widgets/screen_header.dart';
import '../../../../core/widgets/state_views.dart';
import '../../domain/entities/memory.dart';
import '../../domain/repositories/memories_repository.dart';
import '../cubit/memory_details_cubit.dart';

/// Memory details: photo pager ("1 of 4"), title, date and time, place and
/// note. Star toggles favourite; the pencil opens Edit memory.
class MemoryDetailsScreen extends StatelessWidget {
  const MemoryDetailsScreen({super.key, required this.memoryId});

  final String memoryId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => MemoryDetailsCubit(getIt<MemoriesRepository>(), memoryId)..load(),
      child: BlocConsumer<MemoryDetailsCubit, MemoryDetailsState>(
        listener: (context, state) {
          if (state is MemoryDetailsLoaded && state.message != null) {
            showAppSnackBar(context, state.message!);
          }
          if (state is MemoryDetailsDeleted) context.go(AppRoutes.timeline);
        },
        builder: (context, state) => switch (state) {
          MemoryDetailsLoading() || MemoryDetailsDeleted() => const Scaffold(body: AppLoader()),
          MemoryDetailsFailure(:final error) => Scaffold(
              body: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      const ScreenHeader(title: 'Memory', fallbackRoute: AppRoutes.timeline),
                      AppGap.h20,
                      error.isNotImplemented
                          ? const ComingSoonNote(message: 'Opening a memory will work as soon as the server can send it.')
                          : ErrorState(message: error.message, onRetry: () => context.read<MemoryDetailsCubit>().load()),
                    ],
                  ),
                ),
              ),
            ),
          MemoryDetailsLoaded(:final memory) => _Details(memory: memory),
        },
      ),
    );
  }
}

class _Details extends StatefulWidget {
  const _Details({required this.memory});

  final Memory memory;

  @override
  State<_Details> createState() => _DetailsState();
}

class _DetailsState extends State<_Details> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final memory = widget.memory;
    final palette = context.palette;
    final photos = memory.photos.isNotEmpty
        ? memory.photos
        : [if (memory.coverImage != null) memory.coverImage!];
    final cubit = context.read<MemoryDetailsCubit>();

    // Split the title so its last word gets the green accent font, as in the
    // designs ("Dahab with the **cousins**").
    final words = memory.title.trim().split(RegExp(r'\s+'));
    final before = words.length > 1 ? '${words.sublist(0, words.length - 1).join(' ')} ' : '';
    final accent = words.last;

    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          SizedBox(
            height: 360,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (photos.isEmpty)
                  const CoverPhoto(null)
                else
                  PageView.builder(
                    itemCount: photos.length,
                    onPageChanged: (index) => setState(() => _page = index),
                    itemBuilder: (context, index) => CoverPhoto(photos[index], label: memory.title),
                  ),
                Positioned(
                  top: MediaQuery.paddingOf(context).top + 10,
                  left: 16,
                  right: 16,
                  child: Row(
                    children: [
                      CircleIconButton(
                        icon: Icons.arrow_back_ios_new,
                        tooltip: 'Back',
                        onPressed: () => context.canPop() ? context.pop() : context.go(AppRoutes.timeline),
                      ),
                      const Spacer(),
                      CircleIconButton(
                        icon: memory.isFavourite ? Icons.star_rounded : Icons.star_outline_rounded,
                        tooltip: memory.isFavourite ? 'Remove from favourites' : 'Add to favourites',
                        foreground: memory.isFavourite ? AppColors.green : AppColors.ink,
                        onPressed: cubit.toggleFavourite,
                      ),
                      AppGap.w8,
                      CircleIconButton(
                        icon: Icons.edit_outlined,
                        tooltip: 'Edit memory',
                        onPressed: () async {
                          final changed = await context.push<bool>(AppRoutes.editMemoryPath(memory.id));
                          if (changed == true) cubit.load();
                        },
                      ),
                    ],
                  ),
                ),
                if (photos.length > 1)
                  Positioned(
                    right: 16,
                    bottom: 14,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      color: AppColors.card,
                      child: Text(
                        '${_page + 1} of ${photos.length}',
                        style: AppTextStyles.body(size: 12, weight: FontWeight.w700, color: AppColors.ink),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AccentTitle(before: before, accent: accent, size: 30, color: palette.ink),
                AppGap.h8,
                Text(
                  [
                    AppDateFormat.fullDate(memory.memoryDate),
                    if (memory.memoryTime != null) memory.memoryTime!,
                  ].join(' · '),
                  style: AppTextStyles.body(size: 14, color: palette.muted),
                ),
                if (memory.placeName != null) ...[
                  AppGap.h16,
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: palette.card, borderRadius: BorderRadius.circular(14)),
                    child: Row(
                      children: [
                        Icon(Icons.location_on_outlined, color: palette.accent),
                        AppGap.w10,
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(memory.placeName!, style: AppTextStyles.body(weight: FontWeight.w700, color: palette.ink)),
                              if (memory.placeAddress != null)
                                Text(memory.placeAddress!, style: AppTextStyles.body(size: 13, color: palette.muted)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (memory.hasNote) ...[
                  AppGap.h20,
                  Text(memory.description!, style: AppTextStyles.body(size: 16, height: 1.55, color: palette.ink)),
                ],
                if (memory.tags.isNotEmpty) ...[
                  AppGap.h16,
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final tag in memory.tags)
                        Chip(label: Text(tag), backgroundColor: palette.accentSoft, side: BorderSide.none),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
