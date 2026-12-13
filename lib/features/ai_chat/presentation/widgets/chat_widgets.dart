import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/helpers/date_format.dart';
import '../../../../core/sky/sky_theme.dart';
import '../../../../core/sky/sky_widgets.dart';
import '../../../../core/widgets/app_image.dart';
import '../../domain/entities/chat.dart';

/// The user's question: a mint-tinted bubble on the right.
class QuestionBubble extends StatelessWidget {
  const QuestionBubble({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return Align(
      alignment: Alignment.centerRight,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .78),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: tokens.accent.withValues(alpha: .16),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(18),
              topRight: Radius.circular(18),
              bottomLeft: Radius.circular(18),
              bottomRight: Radius.circular(4),
            ),
            border: Border.all(color: tokens.accent.withValues(alpha: .45)),
          ),
          child: Text(text, style: Sky.body2(size: 15, color: tokens.fg, height: 1.4)),
        ),
      ),
    );
  }
}

/// The AI's answer (or a failure note) on the left, with the memories it
/// used as small cards under it.
class AnswerBubble extends StatelessWidget {
  const AnswerBubble({super.key, required this.message, this.onOpenMemory, this.onRetry});

  final ChatMessage message;
  final ValueChanged<ChatMemory>? onOpenMemory;

  /// Shown as "Try again" under a failure.
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    final failed = message.isFailure;
    final errorColor = tokens.day ? const Color(0xFFC0392B) : Sky.error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .84),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            decoration: BoxDecoration(
              color: tokens.card,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(18),
                topRight: Radius.circular(18),
                bottomLeft: Radius.circular(4),
                bottomRight: Radius.circular(18),
              ),
              border: Border.all(color: failed ? errorColor.withValues(alpha: .45) : tokens.cardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(failed ? '✧ ${message.text}' : message.text,
                    style: Sky.body2(size: 15, color: failed ? errorColor : tokens.fg, height: 1.45)),
                if (failed && onRetry != null) ...[
                  const SizedBox(height: 8),
                  SkyLink(label: 'Try again', onTap: onRetry, size: 14),
                ],
              ],
            ),
          ),
        ),
        if (message.memories.isNotEmpty) ...[
          const SizedBox(height: 8),
          SizedBox(
            height: 64,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: message.memories.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final memory = message.memories[i];
                return ChatMemoryCard(memory: memory, onTap: onOpenMemory == null ? null : () => onOpenMemory!(memory));
              },
            ),
          ),
        ],
      ],
    );
  }
}

/// A small card for a memory the AI used. Tapping opens Memory details.
class ChatMemoryCard extends StatelessWidget {
  const ChatMemoryCard({super.key, required this.memory, this.onTap});

  final ChatMemory memory;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    final meta = [
      if (memory.memoryDate != null) AppDateFormat.shortDate(memory.memoryDate!),
      if (memory.placeName != null) memory.placeName!,
    ].join(' · ');
    return Semantics(
      button: onTap != null,
      label: 'Memory: ${memory.title}${meta.isEmpty ? '' : ', $meta'}',
      excludeSemantics: true,
      child: GlassCard(
        onTap: onTap,
        radius: 16,
        padding: const EdgeInsets.all(8),
        child: SizedBox(
          width: 196,
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: memory.coverImage == null
                    ? Container(
                        width: 46,
                        height: 46,
                        color: tokens.accent.withValues(alpha: .12),
                        alignment: Alignment.center,
                        child: Text('✦', style: Sky.body2(size: 18, color: tokens.accent)),
                      )
                    : AppImage(memory.coverImage!, width: 46, height: 46),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(memory.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Sky.body2(size: 14, weight: FontWeight.w700, color: tokens.fg)),
                    if (meta.isNotEmpty)
                      Text(meta, maxLines: 1, overflow: TextOverflow.ellipsis, style: Sky.body2(size: 12, color: tokens.muted)),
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

/// Three dots that rise and fall while the AI is answering.
class TypingIndicator extends StatefulWidget {
  const TypingIndicator({super.key});

  @override
  State<TypingIndicator> createState() => _TypingIndicatorState();
}

class _TypingIndicatorState extends State<TypingIndicator> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))
    ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return Semantics(
      label: 'The AI is typing',
      liveRegion: true,
      child: Align(
        alignment: Alignment.centerLeft,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: tokens.card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: tokens.cardBorder),
          ),
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < 3; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Builder(builder: (context) {
                    final phase = (_c.value - i * .18) * 2 * math.pi;
                    final lift = math.max(0.0, math.sin(phase));
                    return Transform.translate(
                      offset: Offset(0, -4 * lift),
                      child: Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: tokens.accent.withValues(alpha: .45 + .55 * lift),
                          shape: BoxShape.circle,
                        ),
                      ),
                    );
                  }),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
