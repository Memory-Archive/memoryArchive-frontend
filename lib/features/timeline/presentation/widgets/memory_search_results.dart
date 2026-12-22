import 'package:flutter/material.dart';

import '../../../../core/helpers/date_format.dart';
import '../../../../core/sky/sky_theme.dart';
import '../../../../core/sky/sky_widgets.dart';
import '../../../../core/widgets/app_image.dart';
import '../../../memories/domain/entities/memory_search_hit.dart';
import '../cubit/memory_search_cubit.dart';

/// "Any time" and one chip per year, under the search box.
class SearchYearChips extends StatelessWidget {
  const SearchYearChips({super.key, required this.years, required this.selected, required this.onSelect});

  final List<int> years;
  final int? selected;
  final ValueChanged<int?> onSelect;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 32,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          SkyChip('Any time', selected: selected == null, onTap: () => onSelect(null)),
          for (final year in years) ...[
            const SizedBox(width: 8),
            SkyChip('$year', selected: selected == year, onTap: () => onSelect(year)),
          ],
        ],
      ),
    );
  }
}

/// The results that replace the Timeline while searching: "6 stars feel
/// like this", then one row per memory, best match first.
class MemorySearchResults extends StatelessWidget {
  const MemorySearchResults({super.key, required this.state, required this.onOpen, required this.onRetry});

  final MemorySearchState state;
  final ValueChanged<MemorySearchHit> onOpen;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    switch (state.status) {
      case MemorySearchStatus.idle:
        return Padding(
          padding: const EdgeInsets.only(top: 18),
          child: Text('Type a feeling, a place or a moment.', style: Sky.body2(size: 14, color: tokens.muted)),
        );
      case MemorySearchStatus.searching:
        return const Padding(padding: EdgeInsets.only(top: 40), child: Center(child: SkyLoader()));
      case MemorySearchStatus.failure:
        return Padding(
          padding: const EdgeInsets.only(top: 24),
          child: SkyMessage(
            title: "Search didn't answer",
            message: state.error ?? 'Something went wrong.',
            action: 'Try again',
            onAction: onRetry,
          ),
        );
      case MemorySearchStatus.results when state.hits.isEmpty:
        return const Padding(
          padding: EdgeInsets.only(top: 24),
          child: SkyMessage(
            title: 'No stars feel like that',
            message: 'Try other words: a place, a person, a season or a feeling.',
          ),
        );
      case MemorySearchStatus.results:
        final count = state.hits.length;
        return ListView.separated(
          padding: const EdgeInsets.only(top: 14, bottom: 24),
          itemCount: count + 1,
          separatorBuilder: (_, i) => SizedBox(height: i == 0 ? 12 : 10),
          itemBuilder: (context, i) {
            if (i == 0) {
              final keyword = state.keywordMatches;
              final header = Row(
                children: [
                  Expanded(
                    child: Text.rich(TextSpan(children: [
                      TextSpan(
                        text: '$count ${count == 1 ? 'star' : 'stars'}',
                        style: Sky.body2(size: 15, weight: FontWeight.w700, color: tokens.accent),
                      ),
                      TextSpan(
                        text: keyword
                            ? (count == 1 ? ' matches your words' : ' match your words')
                            : (count == 1 ? ' feels like this' : ' feel like this'),
                        style: Sky.body2(size: 15, weight: FontWeight.w700, color: tokens.fg),
                      ),
                    ])),
                  ),
                  Text(keyword ? 'Newest first' : 'Best match', style: Sky.body2(size: 12, color: tokens.muted)),
                ],
              );
              return Semantics(
                liveRegion: true,
                child: !keyword
                    ? header
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          header,
                          const SizedBox(height: 4),
                          // Semantic search was down (503); these are word matches.
                          Text(
                            'Showing keyword matches. Search by meaning is unavailable right now.',
                            style: Sky.body2(size: 12, color: tokens.muted),
                          ),
                        ],
                      ),
              );
            }
            final hit = state.hits[i - 1];
            return Rise(
              key: ValueKey('hit-${hit.memory.id}'),
              delay: Duration(milliseconds: 40 * (i - 1).clamp(0, 6)),
              child: SearchResultRow(hit: hit, words: state.words, onTap: () => onOpen(hit)),
            );
          },
        );
    }
  }
}

/// One result: photo, title, match %, date · place, a match bar, and the
/// note with the searched words highlighted.
class SearchResultRow extends StatelessWidget {
  const SearchResultRow({super.key, required this.hit, required this.words, required this.onTap});

  final MemorySearchHit hit;
  final List<String> words;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    final m = hit.memory;
    final percent = hit.percent;
    final meta = [
      AppDateFormat.shortDate(m.memoryDate),
      if (m.placeName != null) m.placeName!,
    ].join(' · ').toUpperCase();
    final note = m.description?.trim();

    return Semantics(
      button: true,
      label: '${m.title}, $meta${percent == null ? '' : ', $percent percent match'}',
      excludeSemantics: true,
      child: GlassCard(
        onTap: onTap,
        radius: 18,
        padding: const EdgeInsets.all(10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: m.coverImage == null
                  ? Container(
                      width: 56,
                      height: 56,
                      color: tokens.accent.withValues(alpha: .12),
                      alignment: Alignment.center,
                      child: Text('✦', style: Sky.body2(size: 20, color: tokens.accent)),
                    )
                  : AppImage(m.coverImage!, width: 56, height: 56),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(m.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Sky.body2(size: 15, weight: FontWeight.w700, color: tokens.fg)),
                      ),
                      if (percent != null) ...[
                        const SizedBox(width: 8),
                        Text('$percent%', style: Sky.body2(size: 12, weight: FontWeight.w700, color: tokens.accent)),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(meta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Sky.label(color: tokens.muted).copyWith(fontSize: 10, letterSpacing: .8)),
                  if (percent != null) ...[
                    const SizedBox(height: 6),
                    _MatchBar(value: percent / 100),
                  ],
                  if (note != null && note.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text.rich(
                      _highlight(note, words, Sky.body2(size: 13, color: tokens.muted, height: 1.35), tokens),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The note with every searched word marked, like a highlighter.
  static TextSpan _highlight(String text, List<String> words, TextStyle style, SkyTokens tokens) {
    if (words.isEmpty) return TextSpan(text: text, style: style);
    final pattern = RegExp(words.map(RegExp.escape).join('|'), caseSensitive: false);
    final spans = <TextSpan>[];
    var last = 0;
    for (final match in pattern.allMatches(text)) {
      if (match.start > last) spans.add(TextSpan(text: text.substring(last, match.start)));
      spans.add(TextSpan(
        text: match.group(0),
        style: TextStyle(color: tokens.fg, backgroundColor: tokens.accent.withValues(alpha: .22)),
      ));
      last = match.end;
    }
    if (last < text.length) spans.add(TextSpan(text: text.substring(last)));
    return TextSpan(style: style, children: spans);
  }
}

class _MatchBar extends StatelessWidget {
  const _MatchBar({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: SizedBox(
        height: 3,
        child: Stack(
          children: [
            Positioned.fill(child: ColoredBox(color: tokens.accent.withValues(alpha: .15))),
            FractionallySizedBox(
              widthFactor: value.clamp(0, 1),
              heightFactor: 1,
              child: ColoredBox(color: tokens.accent),
            ),
          ],
        ),
      ),
    );
  }
}
