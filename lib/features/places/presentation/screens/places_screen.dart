import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/themes/app_palette.dart';
import '../../../../core/themes/app_spacing.dart';
import '../../../../core/themes/app_text_styles.dart';
import '../../../../core/widgets/app_bottom_nav.dart';
import '../../../../core/widgets/circle_icon_button.dart';
import '../../../../core/widgets/photo_views.dart';
import '../../../../core/widgets/state_views.dart';
import '../../domain/entities/place.dart';
import '../../domain/repositories/places_repository.dart';
import '../cubit/places_cubit.dart';

/// Places tab: search, All / Visited / Want to visit, and Add place.
class PlacesScreen extends StatelessWidget {
  const PlacesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => PlacesCubit(getIt<PlacesRepository>())..load(),
      child: const _PlacesView(),
    );
  }
}

class _PlacesView extends StatelessWidget {
  const _PlacesView();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: BlocBuilder<PlacesCubit, PlacesState>(
          builder: (context, state) {
            final cubit = context.read<PlacesCubit>();
            return RefreshIndicator(
              onRefresh: cubit.load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                children: [
                  Row(
                    children: [
                      Expanded(child: Text('Places', style: AppTextStyles.display(size: 30, color: palette.ink))),
                      CircleIconButton(
                        icon: Icons.map_outlined,
                        tooltip: 'Show on map',
                        background: palette.card,
                        foreground: palette.ink,
                        onPressed: () async {
                          await context.push(AppRoutes.placesMap);
                          cubit.load();
                        },
                      ),
                      AppGap.w8,
                      FilledButton.icon(
                        onPressed: () async {
                          final added = await context.push<bool>(AppRoutes.addPlace);
                          if (added == true) cubit.load();
                        },
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Add place'),
                        style: FilledButton.styleFrom(
                          backgroundColor: palette.accent,
                          foregroundColor: palette.onAccent,
                          shape: const StadiumBorder(),
                          minimumSize: const Size(0, AppSizes.touch),
                        ),
                      ),
                    ],
                  ),
                  AppGap.h12,
                  TextField(
                    onChanged: cubit.search,
                    textInputAction: TextInputAction.search,
                    decoration: const InputDecoration(
                      hintText: 'Search your places',
                      prefixIcon: Icon(Icons.search),
                    ),
                  ),
                  AppGap.h12,
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final filter in PlacesFilter.values)
                        ChoiceChip(
                          label: Text('${_label(filter)} · ${state.count(filter)}'),
                          selected: state.filter == filter,
                          onSelected: (_) => cubit.setFilter(filter),
                          showCheckmark: false,
                          selectedColor: palette.accent,
                          backgroundColor: palette.card,
                          side: BorderSide(color: palette.line),
                          labelStyle: AppTextStyles.body(
                            size: 13,
                            weight: FontWeight.w700,
                            color: state.filter == filter ? palette.onAccent : palette.ink,
                          ),
                          shape: const StadiumBorder(),
                        ),
                    ],
                  ),
                  AppGap.h16,
                  ..._list(context, state),
                ],
              ),
            );
          },
        ),
      ),
      bottomNavigationBar: const AppBottomNav(current: AppTab.places),
    );
  }

  static String _label(PlacesFilter filter) => switch (filter) {
        PlacesFilter.all => 'All',
        PlacesFilter.visited => 'Visited',
        PlacesFilter.planned => 'Want to visit',
      };

  List<Widget> _list(BuildContext context, PlacesState state) {
    switch (state.status) {
      case PlacesStatus.loading:
        return const [AppLoader()];
      case PlacesStatus.comingSoon:
        return const [
          ComingSoonNote(
            message: "Your list of places will show here once the server's saved places are ready. "
                'Adding a place already creates it on the server.',
          ),
        ];
      case PlacesStatus.failure:
        return [
          ErrorState(
            message: state.error?.message ?? AppStrings.genericError,
            onRetry: context.read<PlacesCubit>().load,
          ),
        ];
      case PlacesStatus.loaded:
        final places = state.visible;
        if (places.isEmpty) {
          return [
            EmptyState(
              icon: Icons.location_on_outlined,
              title: state.places.isEmpty ? 'No places yet' : 'Nothing here',
              message: state.places.isEmpty
                  ? 'Save the spots you love and the ones you still want to see.'
                  : 'No places match this filter.',
            ),
          ];
        }
        return [
          for (final place in places) ...[
            _PlaceRow(
              savedPlace: place,
              onTap: () async {
                await context.push(AppRoutes.placeDetailsPath(place.id));
                if (context.mounted) context.read<PlacesCubit>().load();
              },
            ),
            AppGap.h10,
          ],
        ];
    }
  }
}

class _PlaceRow extends StatelessWidget {
  const _PlaceRow({required this.savedPlace, required this.onTap});

  final SavedPlace savedPlace;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final visited = savedPlace.status == PlaceStatus.visited;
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
              const CoverPhoto(null, width: 64, height: 64),
              AppGap.w12,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(savedPlace.name, style: AppTextStyles.body(size: 16, weight: FontWeight.w700, color: palette.ink)),
                    if (savedPlace.place.address != null)
                      Text(savedPlace.place.address!, style: AppTextStyles.body(size: 13, color: palette.muted)),
                    AppGap.h4,
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: visited ? palette.accentSoft : palette.background,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: visited ? palette.accentSoft : palette.line),
                      ),
                      child: Text(
                        savedPlace.status.label,
                        style: AppTextStyles.body(size: 11, weight: FontWeight.w700, color: palette.accent),
                      ),
                    ),
                  ],
                ),
              ),
              if (savedPlace.isFavourite) Icon(Icons.star_rounded, color: palette.accent, size: 20),
              Icon(Icons.chevron_right, color: palette.muted),
            ],
          ),
        ),
      ),
    );
  }
}
