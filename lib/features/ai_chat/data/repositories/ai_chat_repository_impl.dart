import '../../../../core/networking/api_result.dart';
import '../../../../core/networking/safe_api_call.dart';
import '../../domain/entities/chat.dart';
import '../../domain/repositories/ai_chat_repository.dart';
import '../data_sources/ai_chat_remote_data_source.dart';

class AiChatRepositoryImpl implements AiChatRepository {
  AiChatRepositoryImpl(this._remote);

  final AiChatRemoteDataSource _remote;

  @override
  Future<ApiResult<ChatAnswer>> ask(String message) => safeApiCall(() => _remote.ask(message.trim()));
}
