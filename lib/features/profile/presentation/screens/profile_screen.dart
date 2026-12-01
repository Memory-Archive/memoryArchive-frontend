import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/session/session_manager.dart';
import '../../../../core/themes/app_colors.dart';
import '../../../../core/themes/app_palette.dart';
import '../../../../core/themes/app_spacing.dart';
import '../../../../core/themes/app_text_styles.dart';
import '../../../../core/widgets/app_bottom_nav.dart';
import '../../../../core/widgets/circle_icon_button.dart';
import '../../../../core/widgets/photo_views.dart';
import '../../../memories/data/local/memory_drafts_store.dart';
import '../../../memories/domain/repositories/memories_repository.dart';
import '../../../places/domain/repositories/places_repository.dart';
import '../../domain/repositories/profile_repository.dart';
import '../cubit/profile_cubit.dart';

/// Profile: avatar, name, @username, bio; memories · places · years; Edit
/// profile; Favourites and Drafts; a grid of recent memories.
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

class _ProfileView extends StatelessWidget {
  const _ProfileView();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final drafts = getIt<MemoryDraftsStore>();
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: BlocBuilder<ProfileCubit, ProfileState>(
          builder: (context, state) {
            final user = state.user;
            final bio = user?.bio;
            return RefreshIndicator(
              onRefresh: context.read<ProfileCubit>().load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: CircleIconButton(
                      icon: Icons.settings_outlined,
                      tooltip: 'Settings',
                      background: palette.card,
                      foreground: palette.ink,
                      onPressed: () => context.push(AppRoutes.settings),
                    ),
                  ),
                  Row(
                    children: [
                      Container(
                        width: 84,
                        height: 84,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(color: AppColors.green, shape: BoxShape.circle),
                        child: Text(user?.initial ?? '?', style: AppTextStyles.display(size: 36, color: AppColors.card)),
                      ),
                      AppGap.w12,
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(user?.nameToShow ?? '', style: AppTextStyles.display(size: 26, color: palette.ink)),
                            AppGap.h4,
                            Text('@${user?.username ?? ''}', style: AppTextStyles.body(size: 14, color: palette.muted)),
                            if (bio != null && bio.isNotEmpty) ...[
                              AppGap.h4,
                              Text(bio, style: AppTextStyles.hand(size: 20, color: palette.ink)),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  AppGap.h20,
                  Row(
                    children: [
                      Expanded(child: _Stat(value: state.memoryCount, label: 'memories', loading: state.loading)),
                      AppGap.w8,
                      Expanded(child: _Stat(value: state.placeCount, label: 'places', loading: state.loading)),
                      AppGap.w8,
                      Expanded(child: _Stat(value: state.years, label: 'years', loading: state.loading)),
                    ],
                  ),
                  AppGap.h16,
                  OutlinedButton(
                    onPressed: () async {
                      await context.push(AppRoutes.editProfile);
                      if (context.mounted) context.read<ProfileCubit>().load();
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: palette.ink,
                      minimumSize: const Size(double.infinity, 46),
                      side: BorderSide(color: palette.ink, width: 1.5),
                      shape: const StadiumBorder(),
                    ),
                    child: Text('Edit profile', style: AppTextStyles.body(weight: FontWeight.w700, color: palette.ink)),
                  ),
                  AppGap.h12,
                  ListenableBuilder(
                    listenable: drafts,
                    builder: (context, _) => Row(
                      children: [
                        Expanded(
                          child: _Shortcut(
                            icon: Icons.star_rounded,
                            title: 'Favourites',
                            subtitle: 'Starred memories and places',
                            onTap: () => context.push(AppRoutes.favourites),
                          ),
                        ),
                        AppGap.w8,
                        Expanded(
                          child: _Shortcut(
                            icon: Icons.edit_outlined,
                            title: 'Drafts',
                            subtitle: drafts.count == 0 ? 'None' : '${drafts.count} unfinished',
                            onTap: () => context.push(AppRoutes.drafts),
                          ),
                        ),
                      ],
                    ),
                  ),
                  AppGap.h16,
                  if (state.memories.isNotEmpty)
                    GridView.count(
                      crossAxisCount: 3,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 4,
                      crossAxisSpacing: 4,
                      children: [
                        for (final memory in state.memories)
                          InkWell(
                            onTap: () => context.push(AppRoutes.memoryDetailsPath(memory.id)),
                            child: memory.coverImage != null
                                ? CoverPhoto(memory.coverImage, label: memory.title)
                                : Container(
                                    color: AppColors.mint,
                                    alignment: Alignment.center,
                                    padding: const EdgeInsets.all(8),
                                    child: Text(
                                      memory.title,
                                      textAlign: TextAlign.center,
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTextStyles.hand(size: 20, color: AppColors.greenDark),
                                    ),
                                  ),
                          ),
                      ],
                    ),
                ],
              ),
            );
          },
        ),
      ),
      bottomNavigationBar: const AppBottomNav(current: AppTab.profile),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, required this.loading});

  final int? value;
  final String label;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: palette.card, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            loading ? '…' : (value?.toString() ?? '–'),
            style: AppTextStyles.display(size: 24, color: palette.ink),
          ),
          Text(label, style: AppTextStyles.body(size: 12, color: palette.muted)),
        ],
      ),
    );
  }
}

class _Shortcut extends StatelessWidget {
  const _Shortcut({required this.icon, required this.title, required this.subtitle, required this.onTap});

  final IconData icon;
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
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Icon(icon, color: palette.accent),
              AppGap.w10,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppTextStyles.body(size: 14, weight: FontWeight.w700, color: palette.ink)),
                    Text(subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.body(size: 12, color: palette.muted)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
