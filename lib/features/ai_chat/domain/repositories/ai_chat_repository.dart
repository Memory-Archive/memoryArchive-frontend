import '../../../../core/networking/api_result.dart';
import '../entities/chat.dart';

abstract interface class AiChatRepository {
  /// `POST /ai/chat` with `{ message }`: an answer from the user's own
  /// memories, and the memories it used.
  Future<ApiResult<ChatAnswer>> ask(String message);
}
