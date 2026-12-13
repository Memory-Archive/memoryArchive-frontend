import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/sky/sky_theme.dart';
import '../../../../core/sky/sky_widgets.dart';
import '../../domain/entities/place_suggestion.dart';
import '../cubit/suggestions_cubit.dart';

/// "Suggested for you" on the Places tab: horizontally scrolling cards with
/// the place, its area and why it's suggested. "Want to visit" saves it
/// (and the card leaves); the stars send feedback. Needs a
/// [SuggestionsCubit] above it.
class SuggestedForYouSection extends StatelessWidget {
  const SuggestedForYouSection({super.key, this.onSaved});

  /// Called after a suggestion is saved, so the places list can reload.
  final VoidCallback? onSaved;

  static const double cardWidth = 252;
  static const double cardHeight = 124;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return BlocBuilder<SuggestionsCubit, SuggestionsState>(
      builder: (context, state) {
        final cubit = context.read<SuggestionsCubit>();
        final count = state.status == SuggestionsStatus.loaded ? state.suggestions.length : 0;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Text('✦ ', style: Sky.label(color: tokens.accent)),
                Expanded(
                  child: Text(
                    count > 0 ? 'SUGGESTED FOR YOU · $count' : 'SUGGESTED FOR YOU',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Sky.label(color: tokens.muted).copyWith(letterSpacing: 12 * .16),
                  ),
                ),
                SkyLink(
                  label: state.collapsed ? 'Show' : 'Hide',
                  size: 12,
                  onTap: cubit.toggleCollapsed,
                ),
              ],
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: state.collapsed
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: _body(context, state, cubit),
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _body(BuildContext context, SuggestionsState state, SuggestionsCubit cubit) {
    switch (state.status) {
      case SuggestionsStatus.loading:
        return const _Note(loading: true, text: 'Finding places you might like…');
      case SuggestionsStatus.unavailable:
        return _Note(text: AppStrings.aiUnavailable, action: 'Try again', onAction: cubit.load);
      case SuggestionsStatus.failure:
        return _Note(text: state.error?.message ?? AppStrings.genericError, action: 'Try again', onAction: cubit.load);
      case SuggestionsStatus.loaded when state.suggestions.isEmpty:
        return const _Note(text: 'Save a few places to get suggestions');
      case SuggestionsStatus.loaded:
        return SizedBox(
          height: cardHeight,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: state.suggestions.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, i) {
              final s = state.suggestions[i];
              return Rise(
                key: ValueKey('suggestion-${s.id}'),
                delay: Duration(milliseconds: 60 * i.clamp(0, 4)),
                child: SuggestionCard(
                  suggestion: s,
                  rating: state.ratings[s.id] ?? 0,
                  saving: state.saving.contains(s.id),
                  leaving: state.leaving.contains(s.id),
                  onSave: () => _save(context, cubit, s),
                  onRate: (stars) => _rate(context, cubit, s, stars),
                ),
              );
            },
          ),
        );
    }
  }

  Future<void> _save(BuildContext context, SuggestionsCubit cubit, PlaceSuggestion s) async {
    HapticFeedback.lightImpact();
    final outcome = await cubit.save(s);
    if (outcome == null || !context.mounted) return;
    showSkyToast(context, outcome.message);
    if (outcome.ok) onSaved?.call();
  }

  Future<void> _rate(BuildContext context, SuggestionsCubit cubit, PlaceSuggestion s, int stars) async {
    HapticFeedback.selectionClick();
    final outcome = await cubit.rate(s, stars);
    if (outcome == null || !context.mounted) return;
    showSkyToast(context, outcome.message);
  }
}

/// One suggestion: name, area, reason, stars and "Want to visit".
class SuggestionCard extends StatelessWidget {
  const SuggestionCard({
    super.key,
    required this.suggestion,
    required this.rating,
    required this.onSave,
    required this.onRate,
    this.saving = false,
    this.leaving = false,
  });

  final PlaceSuggestion suggestion;

  /// 0 = not rated yet.
  final int rating;
  final bool saving;
  final bool leaving;
  final VoidCallback onSave;
  final ValueChanged<int> onRate;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 300),
      opacity: leaving ? 0 : 1,
      child: AnimatedScale(
        duration: const Duration(milliseconds: 300),
        scale: leaving ? .9 : 1,
        child: GlassCard(
          radius: 18,
          padding: const EdgeInsets.fromLTRB(12, 10, 10, 8),
          child: SizedBox(
            width: SuggestedForYouSection.cardWidth - 22,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(suggestion.name,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: Sky.body2(size: 15, weight: FontWeight.w700, color: tokens.fg)),
                if (suggestion.area != null)
                  Text(suggestion.area!,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: Sky.body2(size: 12, color: tokens.muted)),
                const SizedBox(height: 4),
                Text(suggestion.reason,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: Sky.body2(size: 13, color: tokens.body, height: 1.3)),
                const Spacer(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _Stars(rating: rating, onRate: onRate, name: suggestion.name),
                    const SizedBox(width: 6),
                    // Shrinks with large text instead of overflowing.
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: _SaveButton(saving: saving, onPressed: leaving ? null : onSave, name: suggestion.name),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Stars extends StatelessWidget {
  const _Stars({required this.rating, required this.onRate, required this.name});

  final int rating;
  final ValueChanged<int> onRate;
  final String name;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          Semantics(
            button: true,
            selected: i <= rating,
            label: 'Rate $name $i of 5',
            excludeSemantics: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onRate(i),
              child: SizedBox(
                width: 20,
                height: 30,
                child: Center(
                  child: AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 180),
                    style: Sky.body2(
                      size: i <= rating ? 17 : 15,
                      color: i <= rating ? (tokens.day ? const Color(0xFFC98A00) : Sky.gold) : tokens.muted.withValues(alpha: .6),
                    ),
                    child: Text(i <= rating ? '★' : '☆'),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _SaveButton extends StatelessWidget {
  const _SaveButton({required this.saving, required this.onPressed, required this.name});

  final bool saving;
  final VoidCallback? onPressed;
  final String name;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return Semantics(
      button: true,
      label: 'Save $name to Want to visit',
      excludeSemantics: true,
      child: Tooltip(
        message: 'Save to Want to visit',
        child: GestureDetector(
          onTap: saving ? null : onPressed,
          child: Container(
            height: 30,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Sky.mint,
              borderRadius: BorderRadius.circular(999),
              boxShadow: tokens.day ? null : const [BoxShadow(color: Color(0x592FE0A0), blurRadius: 12)],
            ),
            alignment: Alignment.center,
            child: saving
                ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Sky.onMint))
                : Text('+ Want to visit', style: Sky.body2(size: 12, weight: FontWeight.w700, color: Sky.onMint)),
          ),
        ),
      ),
    );
  }
}

/// A one-line glass note for loading, empty and error states.
class _Note extends StatelessWidget {
  const _Note({required this.text, this.loading = false, this.action, this.onAction});

  final String text;
  final bool loading;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return GlassCard(
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          if (loading)
            SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: tokens.accent))
          else
            Text('✧', style: Sky.body2(size: 16, color: tokens.accent)),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: Sky.body2(size: 13, color: tokens.muted, height: 1.35))),
          if (action != null && onAction != null) ...[
            const SizedBox(width: 8),
            SkyLink(label: action!, onTap: onAction, size: 13),
          ],
        ],
      ),
    );
  }
}
