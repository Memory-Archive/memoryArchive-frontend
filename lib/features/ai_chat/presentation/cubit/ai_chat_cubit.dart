import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/networking/api_result.dart';
import '../../domain/entities/chat.dart';
import '../../domain/repositories/ai_chat_repository.dart';

class AiChatState {
  const AiChatState({this.messages = const [], this.sending = false});

  /// Oldest first. Kept in memory only: leaving the screen clears it.
  final List<ChatMessage> messages;

  /// True while waiting for an answer (shows the typing dots).
  final bool sending;

  bool get isEmpty => messages.isEmpty && !sending;

  AiChatState copyWith({List<ChatMessage>? messages, bool? sending}) =>
      AiChatState(messages: messages ?? this.messages, sending: sending ?? this.sending);
}

/// Semantic chat: ask a question, get an answer from the user's own
/// memories (`POST /ai/chat`).
class AiChatCubit extends Cubit<AiChatState> {
  AiChatCubit(this._repository) : super(const AiChatState());

  static const int maxLength = 500;

  final AiChatRepository _repository;

  Future<void> send(String text) async {
    final message = text.trim();
    if (message.isEmpty || state.sending) return;
    emit(state.copyWith(messages: [...state.messages, ChatMessage.question(message)], sending: true));
    await _ask(message);
  }

  /// Asks the last question again after a failure.
  Future<void> retry() async {
    if (state.sending || state.messages.isEmpty || !state.messages.last.isFailure) return;
    final messages = [...state.messages]..removeLast();
    final question = messages.lastWhere((m) => m.isQuestion, orElse: () => const ChatMessage.question(''));
    if (question.text.isEmpty) return;
    emit(state.copyWith(messages: messages, sending: true));
    await _ask(question.text);
  }

  /// Starts over (the history is never saved).
  void clear() {
    if (state.sending) return;
    emit(const AiChatState());
  }

  Future<void> _ask(String message) async {
    final result = await _repository.ask(message);
    if (isClosed) return;
    final reply = switch (result) {
      ApiSuccess(:final data) => ChatMessage(kind: ChatMessageKind.answer, text: data.answer, memories: data.memories),
      ApiFailure(:final error) when error.isServiceUnavailable =>
        const ChatMessage(kind: ChatMessageKind.unavailable, text: AppStrings.aiUnavailable),
      ApiFailure(:final error) => ChatMessage(kind: ChatMessageKind.error, text: error.message),
    };
    emit(state.copyWith(messages: [...state.messages, reply], sending: false));
  }
}
