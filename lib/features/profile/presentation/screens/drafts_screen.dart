import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/helpers/date_format.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/themes/app_colors.dart';
import '../../../../core/themes/app_palette.dart';
import '../../../../core/themes/app_spacing.dart';
import '../../../../core/themes/app_text_styles.dart';
import '../../../../core/widgets/app_bottom_nav.dart';
import '../../../../core/widgets/screen_header.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../memories/data/local/memory_drafts_store.dart';

/// Drafts: memories started but not saved, kept on this phone only.
class DraftsScreen extends StatelessWidget {
  const DraftsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = getIt<MemoryDraftsStore>();
    final palette = context.palette;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: store,
          builder: (context, _) {
            final drafts = store.drafts;
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
              children: [
                const ScreenHeader(title: 'Drafts', fallbackRoute: AppRoutes.profile),
                AppGap.h8,
                Text(
                  "Memories you started but didn't save. They're kept on this phone until you finish or delete them.",
                  style: AppTextStyles.body(size: 14, color: palette.muted, height: 1.4),
                ),
                AppGap.h16,
                if (drafts.isEmpty)
                  const EmptyState(
                    icon: Icons.check_rounded,
                    title: 'All caught up',
                    message: 'No unfinished memories.',
                  )
                else
                  for (final draft in drafts) ...[
                    _DraftCard(draft: draft, store: store),
                    AppGap.h12,
                  ],
              ],
            );
          },
        ),
      ),
      bottomNavigationBar: const AppBottomNav(current: AppTab.profile),
    );
  }
}

class _DraftCard extends StatelessWidget {
  const _DraftCard({required this.draft, required this.store});

  final MemoryDraft draft;
  final MemoryDraftsStore store;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final missing = draft.missing;
    final saved = draft.updatedAt;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: palette.card, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            draft.title.trim().isEmpty ? 'Untitled memory' : draft.title,
            style: AppTextStyles.body(size: 16, weight: FontWeight.w700, color: palette.ink),
          ),
          AppGap.h4,
          Text(
            'Saved ${AppDateFormat.shortDate(saved)} · ${AppDateFormat.time(saved.hour, saved.minute)}'
            '${draft.photoCount > 0 ? ' · ${draft.photoCount} photo${draft.photoCount == 1 ? '' : 's'}' : ''}',
            style: AppTextStyles.body(size: 13, color: palette.muted),
          ),
          if (missing.isNotEmpty) ...[
            AppGap.h4,
            Text('Needs ${missing.join(' and ')}', style: AppTextStyles.body(size: 13, color: AppColors.error)),
          ],
          AppGap.h12,
          Row(
            children: [
              FilledButton(
                onPressed: () => context.push(AppRoutes.continueDraftPath(draft.id)),
                style: FilledButton.styleFrom(
                  backgroundColor: palette.accent,
                  foregroundColor: palette.onAccent,
                  shape: const StadiumBorder(),
                ),
                child: const Text('Continue'),
              ),
              AppGap.w8,
              TextButton(
                onPressed: () async {
                  final ok = await confirmAction(
                    context,
                    title: 'Delete this draft?',
                    message: "It's only on this phone, so it can't be recovered.",
                    confirmLabel: 'Delete draft',
                  );
                  if (ok) await store.delete(draft.id);
                },
                style: TextButton.styleFrom(foregroundColor: AppColors.error),
                child: const Text('Delete draft'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
