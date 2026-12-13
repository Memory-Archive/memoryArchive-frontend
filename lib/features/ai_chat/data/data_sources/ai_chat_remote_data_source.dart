import 'package:dio/dio.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/networking/json_helpers.dart';
import '../../domain/entities/chat.dart';
import '../models/chat_answer_dto.dart';

/// `POST /ai/chat`. Not built on the backend yet; until it is, the screen
/// shows "AI is not available right now".
abstract interface class AiChatRemoteDataSource {
  Future<ChatAnswer> ask(String message);
}

class AiChatRemoteDataSourceImpl implements AiChatRemoteDataSource {
  AiChatRemoteDataSourceImpl(this._dio);

  final Dio _dio;

  @override
  Future<ChatAnswer> ask(String message) async {
    final response = await _dio.post<dynamic>(ApiEndpoints.aiChat, data: {'message': message});
    return parseChatAnswer(unwrapData(response.data));
  }
}
