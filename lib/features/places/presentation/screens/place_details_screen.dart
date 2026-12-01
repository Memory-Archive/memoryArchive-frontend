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
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/circle_icon_button.dart';
import '../../../../core/widgets/photo_views.dart';
import '../../../../core/widgets/screen_header.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../memories/domain/repositories/memories_repository.dart';
import '../../domain/entities/place.dart';
import '../../domain/repositories/places_repository.dart';
import '../cubit/place_details_cubit.dart';

/// Place details: name, area, Visited, first visit, address, coordinates,
/// your note, memories here, Add a memory here and Then & Now.
class PlaceDetailsScreen extends StatelessWidget {
  const PlaceDetailsScreen({super.key, required this.placeId});

  /// The saved place's id (`saved_places.id`).
  final String placeId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => PlaceDetailsCubit(getIt<PlacesRepository>(), getIt<MemoriesRepository>(), placeId)..load(),
      child: BlocConsumer<PlaceDetailsCubit, PlaceDetailsState>(
        listener: (context, state) {
          if (state is PlaceDetailsLoaded) {
            if (state.message != null) showAppSnackBar(context, state.message!);
            if (state.removed) context.go(AppRoutes.places);
          }
        },
        builder: (context, state) => switch (state) {
          PlaceDetailsLoading() => const Scaffold(body: AppLoader()),
          PlaceDetailsFailure(:final error) => Scaffold(
              body: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      const ScreenHeader(title: 'Place', fallbackRoute: AppRoutes.places),
                      AppGap.h20,
                      error.isNotImplemented
                          ? const ComingSoonNote(message: "Place details will open once the server's saved places are ready.")
                          : ErrorState(message: error.message, onRetry: () => context.read<PlaceDetailsCubit>().load()),
                    ],
                  ),
                ),
              ),
            ),
          PlaceDetailsLoaded loaded => _Details(state: loaded),
        },
      ),
    );
  }
}

class _Details extends StatelessWidget {
  const _Details({required this.state});

  final PlaceDetailsLoaded state;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final saved = state.savedPlace;
    final place = saved.place;
    final cubit = context.read<PlaceDetailsCubit>();
    final firstVisit = saved.createdAt;

    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          SizedBox(
            height: 260,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CoverPhoto(state.memories.isEmpty ? null : state.memories.first.coverImage, label: place.name),
                Positioned(
                  top: MediaQuery.paddingOf(context).top + 10,
                  left: 16,
                  right: 16,
                  child: Row(
                    children: [
                      CircleIconButton(
                        icon: Icons.arrow_back_ios_new,
                        tooltip: 'Back',
                        onPressed: () => context.canPop() ? context.pop() : context.go(AppRoutes.places),
                      ),
                      const Spacer(),
                      CircleIconButton(
                        icon: saved.isFavourite ? Icons.star_rounded : Icons.star_outline_rounded,
                        tooltip: saved.isFavourite ? 'Remove from favourites' : 'Add to favourites',
                        foreground: saved.isFavourite ? AppColors.green : AppColors.ink,
                        onPressed: cubit.toggleFavourite,
                      ),
                      AppGap.w8,
                      CircleIconButton(
                        icon: Icons.edit_outlined,
                        tooltip: 'Edit place',
                        onPressed: () async {
                          final changed = await context.push<bool>(AppRoutes.editPlacePath(saved.id));
                          if (changed == true) cubit.load();
                        },
                      ),
                    ],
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
                AccentTitle(accent: place.name, size: 30),
                if (place.address != null) ...[
                  AppGap.h4,
                  Text(place.address!, style: AppTextStyles.body(size: 14, color: palette.muted)),
                ],
                AppGap.h10,
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: palette.accentSoft, borderRadius: BorderRadius.circular(999)),
                      child: Text(saved.status.label,
                          style: AppTextStyles.body(size: 12, weight: FontWeight.w700, color: palette.accent)),
                    ),
                    if (saved.status == PlaceStatus.visited && firstVisit != null)
                      Text('First visit ${AppDateFormat.shortMonthYear(firstVisit)}',
                          style: AppTextStyles.body(size: 13, color: palette.muted)),
                  ],
                ),
                AppGap.h16,
                _InfoRow(icon: Icons.map_outlined, text: place.address ?? 'No address'),
                _InfoRow(icon: Icons.my_location_outlined, text: place.coordinatesLabel),
                if (saved.notes != null && saved.notes!.trim().isNotEmpty) ...[
                  AppGap.h16,
                  Text('YOUR NOTE', style: AppTextStyles.eyebrow(color: palette.muted)),
                  AppGap.h6,
                  Text(saved.notes!, style: AppTextStyles.body(size: 15, height: 1.5, color: palette.ink)),
                ],
                AppGap.h20,
                Text(
                  state.memoryCount == null ? 'MEMORIES HERE' : 'MEMORIES HERE · ${state.memoryCount}',
                  style: AppTextStyles.eyebrow(color: palette.muted),
                ),
                AppGap.h8,
                if (state.memories.isEmpty)
                  Text(
                    state.memoryCount == null ? 'Memories will show here once the server sends them.' : 'No memories here yet.',
                    style: AppTextStyles.body(size: 14, color: palette.muted),
                  )
                else
                  SizedBox(
                    height: 96,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: state.memories.length,
                      separatorBuilder: (_, _) => AppGap.w8,
                      itemBuilder: (context, index) {
                        final memory = state.memories[index];
                        return InkWell(
                          onTap: () => context.push(AppRoutes.memoryDetailsPath(memory.id)),
                          child: CoverPhoto(memory.coverImage, width: 96, height: 96, label: memory.title),
                        );
                      },
                    ),
                  ),
                AppGap.h20,
                AppButton(
                  label: 'Add a memory here',
                  icon: Icons.add,
                  onPressed: () => context.push(AppRoutes.createMemoryAtPlacePath(place.id, place.name)),
                ),
                AppGap.h10,
                AppButton(
                  label: 'Then & Now',
                  variant: AppButtonVariant.outline,
                  icon: Icons.compare_outlined,
                  onPressed: () => context.push(AppRoutes.thenNowPath(saved.id)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, size: 18, color: palette.accent),
          AppGap.w10,
          Expanded(child: Text(text, style: AppTextStyles.body(size: 14, color: palette.ink))),
        ],
      ),
    );
  }
}
