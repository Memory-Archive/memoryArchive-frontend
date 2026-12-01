import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/helpers/date_format.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/themes/app_palette.dart';
import '../../../../core/themes/app_spacing.dart';
import '../../../../core/themes/app_text_styles.dart';
import '../../../../core/widgets/app_bottom_nav.dart';
import '../../../../core/widgets/photo_views.dart';
import '../../../../core/widgets/screen_header.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../memories/domain/repositories/memories_repository.dart';
import '../../../places/domain/repositories/places_repository.dart';
import '../cubit/favourites_cubit.dart';

/// Favourites: Memories and Places tabs. Star things from Memory details and
/// Place details.
class FavouritesScreen extends StatelessWidget {
  const FavouritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => FavouritesCubit(getIt<MemoriesRepository>(), getIt<PlacesRepository>())..load(),
      child: DefaultTabController(
        length: 2,
        child: Scaffold(
          body: SafeArea(
            bottom: false,
            child: Builder(
              builder: (context) {
                final palette = context.palette;
                return Column(
                  children: [
                    const Padding(
                      padding: EdgeInsets.fromLTRB(20, 14, 20, 8),
                      child: ScreenHeader(title: 'Favourites', fallbackRoute: AppRoutes.profile),
                    ),
                    TabBar(
                      labelColor: palette.accent,
                      unselectedLabelColor: palette.muted,
                      indicatorColor: palette.accent,
                      labelStyle: AppTextStyles.body(size: 15, weight: FontWeight.w700),
                      tabs: const [Tab(text: 'Memories'), Tab(text: 'Places')],
                    ),
                    Expanded(
                      child: BlocBuilder<FavouritesCubit, FavouritesState>(
                        builder: (context, state) => TabBarView(
                          children: [
                            _TabBody(
                              tab: state.memories,
                              emptyText: 'Star a memory to keep it here.',
                              itemBuilder: (context, index) {
                                final memory = state.memories.items[index];
                                return _Row(
                                  image: memory.coverImage,
                                  title: memory.title,
                                  subtitle: AppDateFormat.shortDate(memory.memoryDate),
                                  onTap: () => context.push(AppRoutes.memoryDetailsPath(memory.id)),
                                );
                              },
                            ),
                            _TabBody(
                              tab: state.places,
                              emptyText: 'Star a place to keep it here.',
                              itemBuilder: (context, index) {
                                final saved = state.places.items[index];
                                return _Row(
                                  image: null,
                                  title: saved.name,
                                  subtitle: [if (saved.place.address != null) saved.place.address!, saved.status.label]
                                      .join(' · '),
                                  onTap: () => context.push(AppRoutes.placeDetailsPath(saved.id)),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          bottomNavigationBar: const AppBottomNav(current: AppTab.profile),
        ),
      ),
    );
  }
}

class _TabBody<T> extends StatelessWidget {
  const _TabBody({required this.tab, required this.emptyText, required this.itemBuilder});

  final FavouritesTab<T> tab;
  final String emptyText;
  final IndexedWidgetBuilder itemBuilder;

  @override
  Widget build(BuildContext context) {
    if (tab.loading) return const AppLoader();
    final Widget child;
    if (tab.comingSoon) {
      child = const ComingSoonNote(message: "Favourites will show here once the server's part is ready.");
    } else if (tab.error != null) {
      child = ErrorState(message: tab.error!.message, onRetry: context.read<FavouritesCubit>().load);
    } else if (tab.items.isEmpty) {
      child = EmptyState(icon: Icons.star_outline_rounded, title: 'Nothing starred yet', message: emptyText);
    } else {
      return ListView.separated(
        padding: const EdgeInsets.all(20),
        itemCount: tab.items.length,
        separatorBuilder: (_, _) => AppGap.h10,
        itemBuilder: itemBuilder,
      );
    }
    return ListView(padding: const EdgeInsets.all(20), children: [child]);
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.image, required this.title, required this.subtitle, required this.onTap});

  final String? image;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Material(
      color: palette.card,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              CoverPhoto(image, width: 60, height: 60),
              AppGap.w12,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppTextStyles.body(size: 15, weight: FontWeight.w700, color: palette.ink)),
                    AppGap.h4,
                    Text(subtitle, style: AppTextStyles.body(size: 13, color: palette.muted)),
                  ],
                ),
              ),
              Icon(Icons.star_rounded, color: palette.accent, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}
