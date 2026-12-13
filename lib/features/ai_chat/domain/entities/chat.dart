/// A memory the AI used for an answer, shown as a small card under it.
class ChatMemory {
  const ChatMemory({
    required this.id,
    required this.title,
    this.memoryDate,
    this.placeName,
    this.coverImage,
  });

  final String id;
  final String title;
  final DateTime? memoryDate;
  final String? placeName;

  /// A photo URL, or an asset path in mock mode.
  final String? coverImage;
}

/// What `POST /ai/chat` answers: the text and the memories it is based on.
class ChatAnswer {
  const ChatAnswer({required this.answer, this.memories = const []});

  final String answer;
  final List<ChatMemory> memories;
}

enum ChatMessageKind {
  /// What the user asked.
  question,

  /// The AI's answer.
  answer,

  /// 503 (or the route isn't built yet): "AI is not available right now".
  unavailable,

  /// Any other failure (no connection, timeout, server error).
  error,
}

/// One bubble in the chat. Kept in memory only, never saved.
class ChatMessage {
  const ChatMessage({required this.kind, required this.text, this.memories = const []});

  const ChatMessage.question(this.text)
      : kind = ChatMessageKind.question,
        memories = const [];

  final ChatMessageKind kind;
  final String text;
  final List<ChatMemory> memories;

  bool get isQuestion => kind == ChatMessageKind.question;
  bool get isFailure => kind == ChatMessageKind.unavailable || kind == ChatMessageKind.error;
}
