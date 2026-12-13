import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/routing/app_routes.dart';
import '../../../../core/sky/sky_page.dart';
import '../../../../core/sky/sky_scene.dart';
import '../../../../core/sky/sky_theme.dart';
import '../../../../core/sky/sky_widgets.dart';
import '../../domain/entities/chat.dart';
import '../cubit/ai_chat_cubit.dart';
import '../widgets/chat_widgets.dart';

/// Semantic chat: ask about your memories in your own words. Answers come
/// from `POST /ai/chat`, with the memories used as cards that open Memory
/// details. The chat is kept in memory only.
class AiChatScreen extends StatefulWidget {
  const AiChatScreen({super.key});

  /// Shown when the chat is empty; tapping one asks it.
  static const List<String> examples = [
    'When did I go to Dahab?',
    "What did we do on Mum's birthday?",
    'Show me my memories by the sea',
  ];

  @override
  State<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends State<AiChatScreen> {
  final _sky = SkyController();
  final _text = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _sky.dispose();
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _send(String text) {
    if (text.trim().isEmpty) return;
    HapticFeedback.lightImpact();
    context.read<AiChatCubit>().send(text);
    _text.clear();
    final size = _sky.size;
    if (size != Size.zero) _sky.burst(Offset(size.width - 40, size.height - 60), 14, speed: 3);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return BlocBuilder<AiChatCubit, AiChatState>(
      builder: (context, state) {
        final cubit = context.read<AiChatCubit>();
        return SkyPage(
          controller: _sky,
          child: Column(
            children: [
              SkyTopBar(
                fallbackRoute: AppRoutes.home,
                center: Center(child: SkyKicker('Ask your sky', color: tokens.muted)),
                actions: [
                  if (state.messages.isNotEmpty)
                    GhostButton.round(symbol: '↺', tooltip: 'New chat', onPressed: state.sending ? null : cubit.clear),
                  if (state.messages.isEmpty) const SizedBox(width: 40),
                ],
              ),
              Expanded(
                child: state.isEmpty
                    ? _EmptyChat(onAsk: _send)
                    : _Messages(
                        state: state,
                        onRetry: cubit.retry,
                        onOpenMemory: (m) => context.push(AppRoutes.memoryDetailsPath(m.id)),
                      ),
              ),
              _Composer(
                controller: _text,
                focusNode: _focus,
                sending: state.sending,
                onSend: () => _send(_text.text),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _EmptyChat extends StatelessWidget {
  const _EmptyChat({required this.onAsk});

  final ValueChanged<String> onAsk;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 26, 22, 16),
      children: [
        Rise(child: SkyKicker('Semantic chat', color: tokens.accent)),
        const SizedBox(height: 8),
        const Rise(child: SkyHeading(before: 'Ask your\n', accent: 'memories', size: 40)),
        const SizedBox(height: 12),
        Rise(
          delay: const Duration(milliseconds: 80),
          child: Text(
            "Ask in your own words. I'll answer from the memories you've saved, and show the ones I used.",
            style: Sky.body2(size: 15, color: tokens.muted, height: 1.45),
          ),
        ),
        const SizedBox(height: 22),
        Rise(delay: const Duration(milliseconds: 140), child: SkyLabel('Try asking', color: tokens.muted)),
        for (var i = 0; i < AiChatScreen.examples.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Rise(
              delay: Duration(milliseconds: 180 + i * 70),
              child: GlassRow(
                leading: '✦',
                title: AiChatScreen.examples[i],
                onTap: () => onAsk(AiChatScreen.examples[i]),
              ),
            ),
          ),
      ],
    );
  }
}

class _Messages extends StatelessWidget {
  const _Messages({required this.state, required this.onRetry, required this.onOpenMemory});

  final AiChatState state;
  final VoidCallback onRetry;
  final ValueChanged<ChatMemory> onOpenMemory;

  @override
  Widget build(BuildContext context) {
    final messages = state.messages;
    final count = messages.length + (state.sending ? 1 : 0);
    // Reversed, so the newest bubble stays at the bottom by the input.
    return ListView.builder(
      reverse: true,
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
      itemCount: count,
      itemBuilder: (context, index) {
        if (state.sending && index == 0) {
          return const Padding(padding: EdgeInsets.only(top: 12), child: TypingIndicator());
        }
        final i = messages.length - 1 - (index - (state.sending ? 1 : 0));
        final message = messages[i];
        final isLast = i == messages.length - 1;
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Rise(
            key: ValueKey('chat-$i'),
            child: message.isQuestion
                ? QuestionBubble(text: message.text)
                : AnswerBubble(
                    message: message,
                    onOpenMemory: onOpenMemory,
                    onRetry: isLast && message.isFailure && !state.sending ? onRetry : null,
                  ),
          ),
        );
      },
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({required this.controller, required this.focusNode, required this.sending, required this.onSend});

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool sending;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final tokens = SkyTokens.of(context);
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: SkyField(
                controller: controller,
                focusNode: focusNode,
                hint: 'Ask about a place, a day, a person…',
                keyboardType: TextInputType.text,
                textInputAction: TextInputAction.send,
                textCapitalization: TextCapitalization.sentences,
                maxLength: AiChatCubit.maxLength,
                maxLines: 4,
                minLines: 1,
                autovalidate: false,
                onSubmitted: (_) => onSend(),
              ),
            ),
            const SizedBox(width: 10),
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: GhostButton.round(
                symbol: '↑',
                tooltip: 'Send',
                color: sending ? tokens.muted : tokens.accent,
                glow: sending ? null : tokens.accent.withValues(alpha: .3),
                onPressed: sending ? null : onSend,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
