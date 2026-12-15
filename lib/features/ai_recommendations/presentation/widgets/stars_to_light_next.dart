import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/sky/sky_theme.dart';
import '../../../../core/sky/sky_widgets.dart';
import '../../../../core/widgets/app_bottom_nav.dart';
import '../../domain/entities/place_suggestion.dart';
import '../cubit/suggestions_cubit.dart';

/// Places → "✦ For you": "Stars to light next", a row of places the AI
/// picked from your own places and memories. Tap a card for why it was
/// picked; + puts it on your Want to go list. Needs a [SuggestionsCubit].
class StarsToLightNext extends StatelessWidget {
  const StarsToLightNext({super.key, required this.onSaved});

  /// A pick was added to Want to go: reload the carousel.
  final VoidCallback onSaved;

  Future<void> _save(BuildContext context, PlaceSuggestion pick) async {
    final outcome = await context.read<SuggestionsCubit>().save(pick);
    if (outcome == null || !context.mounted) return;
    showSkyToast(context, outcome.message);
    if (outcome.ok) onSaved();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return BlocBuilder<SuggestionsCubit, SuggestionsState>(
      builder: (context, state) {
        final cubit = context.read<SuggestionsCubit>();
        final picks = state.suggestions;
        final header = Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22),
          child: Row(
            children: [
              Expanded(
                child: Text.rich(TextSpan(children: [
                  TextSpan(text: 'Stars to ', style: Sky.body2(size: 16, weight: FontWeight.w700, color: tokens.fg)),
                  TextSpan(text: 'light next', style: Sky.body2(size: 16, weight: FontWeight.w700, color: tokens.accent)),
                ])),
              ),
              if (state.status == SuggestionsStatus.loaded && picks.isNotEmpty)
                Text('${picks.length} ${picks.length == 1 ? 'pick' : 'picks'}', style: Sky.body2(size: 12, color: tokens.muted)),
            ],
          ),
        );
        final Widget body = switch (state.status) {
          SuggestionsStatus.loading => const SizedBox(height: 132, child: Center(child: SkyLoader())),
          SuggestionsStatus.unavailable || SuggestionsStatus.failure => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: SkyMessage(
                title: 'No picks right now',
                message: state.status == SuggestionsStatus.unavailable
                    ? AppStrings.aiUnavailable
                    : state.error?.message ?? AppStrings.genericError,
                action: 'Try again',
                onAction: cubit.load,
              ),
            ),
          SuggestionsStatus.loaded when picks.isEmpty => const Padding(
              padding: EdgeInsets.symmetric(horizontal: 22),
              child: SkyMessage(
                title: 'No picks yet',
                message: 'Save a few places and memories, and places you might love will show up here.',
              ),
            ),
          SuggestionsStatus.loaded => SizedBox(
              height: 132,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 22),
                scrollDirection: Axis.horizontal,
                itemCount: picks.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, i) {
                  final pick = picks[i];
                  return AnimatedOpacity(
                    key: ValueKey(pick.id),
                    duration: cubit.leaveDelay,
                    opacity: state.leaving.contains(pick.id) ? 0 : 1,
                    child: Rise(
                      delay: Duration(milliseconds: 60 * i.clamp(0, 5)),
                      child: PickCard(
                        pick: pick,
                        saving: state.saving.contains(pick.id),
                        onAdd: () => _save(context, pick),
                        onTap: () => showPickSheet(context, pick, onAdd: () => _save(context, pick)),
                      ),
                    ),
                  );
                },
              ),
            ),
        };
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [header, const SizedBox(height: 10), body],
        );
      },
    );
  }
}

/// "22 km away", "3.4 km away", or null.
String? _distance(PlaceSuggestion pick) {
  final km = pick.distanceKm;
  if (km == null) return null;
  return '${km < 10 ? km.toStringAsFixed(1) : km.round()} km away';
}

/// One pick: a little night sky with the distance, the name and area, why
/// it was picked, and a round + (add to Want to go).
class PickCard extends StatelessWidget {
  const PickCard({super.key, required this.pick, required this.saving, required this.onAdd, required this.onTap});

  final PlaceSuggestion pick;
  final bool saving;
  final VoidCallback onAdd;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    final distance = _distance(pick);
    return Semantics(
      container: true,
      button: true,
      label: '${pick.name}${pick.area == null ? '' : ', ${pick.area}'}. ${pick.reason}',
      child: GlassCard(
        onTap: onTap,
        radius: 16,
        padding: EdgeInsets.zero,
        child: SizedBox(
          width: 210,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _PickSky(height: 44, distance: distance),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text.rich(
                            TextSpan(children: [
                              TextSpan(text: pick.name, style: Sky.body2(size: 14, weight: FontWeight.w700, color: tokens.fg)),
                              if (pick.area != null)
                                TextSpan(text: '  ${pick.area}', style: Sky.body2(size: 11, color: tokens.muted)),
                            ]),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Text('✦ ${pick.reason}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: Sky.body2(size: 11, color: tokens.muted, height: 1.3)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    saving
                        ? const SizedBox(width: 32, height: 32, child: Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator(strokeWidth: 2)))
                        // Its own node, so a screen reader offers it apart from the card.
                        : Semantics(
                            container: true,
                            child: SizedBox(
                              width: 32,
                              height: 32,
                              child: FittedBox(
                                child: GhostButton.round(symbol: '+', tooltip: 'Add ${pick.name} to Want to go', onPressed: onAdd),
                              ),
                            ),
                          ),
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

/// The top of a pick: a dim seed star in a small sky, with the distance.
class _PickSky extends StatelessWidget {
  const _PickSky({required this.height, this.distance});

  final double height;
  final String? distance;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(15)),
      child: Container(
        height: height,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: tokens.day ? const [Sky.dayBgGlow, Sky.dayBgMid] : const [Sky.bgGlow, Sky.bgMid],
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: [
            if (distance != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: tokens.day ? const Color(0xCCFFFFFF) : const Color(0x99060914),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SkyIconView(SkyIcon.pin, color: tokens.accent, size: 11, stroke: 2.4),
                    const SizedBox(width: 4),
                    Text(distance!, style: Sky.body2(size: 10, weight: FontWeight.w600, color: tokens.fg)),
                  ],
                ),
              ),
            const Spacer(),
            Text('✧', style: Sky.body2(size: 20, color: tokens.accent.withValues(alpha: .8))),
          ],
        ),
      ),
    );
  }
}

/// Tapped pick: why it was picked, how well it fits, stars to rate it (the
/// AI learns from them), and "Add to Want to go".
Future<void> showPickSheet(BuildContext context, PlaceSuggestion pick, {required VoidCallback onAdd}) {
  final cubit = context.read<SuggestionsCubit>();
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    elevation: 0,
    barrierColor: const Color(0x80060914),
    builder: (_) => BlocProvider.value(value: cubit, child: _PickSheet(pick: pick, onAdd: onAdd)),
  );
}

class _PickSheet extends StatelessWidget {
  const _PickSheet({required this.pick, required this.onAdd});

  final PlaceSuggestion pick;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    final distance = _distance(pick);
    final fit = pick.score == null ? null : '${(pick.score!.clamp(0, 1) * 100).round()}% your kind of place';
    // Scrolls on short screens instead of overflowing.
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: GlassCard(
        color: tokens.day ? const Color(0xF2FFFFFF) : const Color(0xF20D161E),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: BlocBuilder<SuggestionsCubit, SuggestionsState>(
          builder: (context, state) {
            final rating = state.ratings[pick.id] ?? 0;
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(color: tokens.cardBorder, borderRadius: BorderRadius.circular(999)),
                  ),
                ),
                const SizedBox(height: 16),
                SkyKicker('Picked for you', color: tokens.accent),
                const SizedBox(height: 6),
                Text(pick.name, style: Sky.heading(size: 28, color: tokens.fg)),
                if (pick.area != null) ...[
                  const SizedBox(height: 4),
                  Text(pick.area!, style: Sky.body2(size: 14, color: tokens.muted)),
                ],
                const SizedBox(height: 14),
                Text('✦ ${pick.reason}', style: Sky.body2(size: 15, color: tokens.fg, height: 1.4)),
                if (distance != null || fit != null) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (distance != null) SkyChip(distance),
                      if (fit != null) SkyChip(fit, highlight: true),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                Text('How does it sound?', style: Sky.body2(size: 13, color: tokens.muted)),
                const SizedBox(height: 4),
                Row(
                  children: [
                    for (var star = 1; star <= 5; star++)
                      Semantics(
                        button: true,
                        selected: star <= rating,
                        label: 'Rate $star of 5',
                        excludeSemantics: true,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () async {
                            final outcome = await context.read<SuggestionsCubit>().rate(pick, star);
                            if (outcome != null && context.mounted) showSkyToast(context, outcome.message);
                          },
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(0, 4, 10, 4),
                            child: Text(star <= rating ? '★' : '☆',
                                style: Sky.body2(size: 24, color: star <= rating ? Sky.gold : tokens.muted)),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                SkyButton(
                  label: '+ Add to Want to go',
                  onPressed: state.saving.contains(pick.id)
                      ? null
                      : () {
                          Navigator.of(context).pop();
                          onAdd();
                        },
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
