import 'package:dawenha/core/constants/app_strings.dart';
import 'package:dawenha/core/networking/api_error.dart';
import 'package:dawenha/core/networking/api_result.dart';
import 'package:dawenha/features/ai_chat/data/data_sources/mock_ai_chat_remote_data_source.dart';
import 'package:dawenha/features/ai_chat/data/models/chat_answer_dto.dart';
import 'package:dawenha/features/ai_chat/domain/entities/chat.dart';
import 'package:dawenha/features/ai_chat/domain/repositories/ai_chat_repository.dart';
import 'package:dawenha/features/ai_chat/presentation/cubit/ai_chat_cubit.dart';
import 'package:dawenha/features/memories/data/data_sources/mock_memories_remote_data_source.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeChatRepository implements AiChatRepository {
  final List<ApiResult<ChatAnswer>> results = [];
  final List<String> asked = [];

  @override
  Future<ApiResult<ChatAnswer>> ask(String message) async {
    asked.add(message);
    return results.removeAt(0);
  }
}

void main() {
  group('POST /ai/chat answer', () {
    test('reads the answer and the memories it used', () {
      final answer = parseChatAnswer({
        'answer': 'You went to Dahab in 2023.',
        'memories': [
          {
            'id': 'm1',
            'title': 'Dahab with the cousins',
            'memoryDate': '2023-11-15',
            'place': {'name': 'Blue Hole'},
            'coverUrl': 'https://example.com/a.jpg',
          },
          {'title': 'no id, skipped'},
        ],
      });
      expect(answer.answer, 'You went to Dahab in 2023.');
      expect(answer.memories, hasLength(1));
      final memory = answer.memories.single;
      expect(memory.id, 'm1');
      expect(memory.placeName, 'Blue Hole');
      expect(memory.memoryDate, DateTime(2023, 11, 15));
    });

    test('accepts reply + sources', () {
      final answer = parseChatAnswer({
        'reply': 'Nothing found.',
        'sources': [
          {'memoryId': 'm2'},
        ],
      });
      expect(answer.answer, 'Nothing found.');
      expect(answer.memories.single.title, 'A memory');
    });
  });

  group('AiChatCubit', () {
    late _FakeChatRepository repo;
    late AiChatCubit cubit;

    setUp(() {
      repo = _FakeChatRepository();
      cubit = AiChatCubit(repo);
    });

    tearDown(() => cubit.close());

    test('shows the question, then the answer with its memories', () async {
      repo.results.add(const ApiSuccess(ChatAnswer(
        answer: 'At Blue Hole.',
        memories: [ChatMemory(id: 'm1', title: 'Dahab')],
      )));
      final future = cubit.send('  When did I go to Dahab?  ');
      expect(cubit.state.sending, isTrue);
      expect(cubit.state.messages.single.text, 'When did I go to Dahab?');
      await future;
      expect(cubit.state.sending, isFalse);
      expect(cubit.state.messages.map((m) => m.kind), [ChatMessageKind.question, ChatMessageKind.answer]);
      expect(cubit.state.messages.last.memories.single.id, 'm1');
    });

    test('503 shows "AI is not available right now", and Try again asks again', () async {
      repo.results.add(ApiFailure(ApiError.fromResponse(503, {'message': 'Search is unavailable'})));
      await cubit.send('Hello');
      expect(cubit.state.messages.last.kind, ChatMessageKind.unavailable);
      expect(cubit.state.messages.last.text, AppStrings.aiUnavailable);

      repo.results.add(const ApiSuccess(ChatAnswer(answer: 'Hi')));
      await cubit.retry();
      expect(repo.asked, ['Hello', 'Hello']);
      expect(cubit.state.messages.map((m) => m.kind), [ChatMessageKind.question, ChatMessageKind.answer]);
    });

    test('a connection problem shows its own message', () async {
      repo.results.add(const ApiFailure(ApiError(type: ApiErrorType.network, message: AppStrings.networkError)));
      await cubit.send('Hello');
      expect(cubit.state.messages.last.kind, ChatMessageKind.error);
      expect(cubit.state.messages.last.text, AppStrings.networkError);
    });

    test('empty messages are ignored and clear() starts over', () async {
      await cubit.send('   ');
      expect(cubit.state.isEmpty, isTrue);
      repo.results.add(const ApiSuccess(ChatAnswer(answer: 'ok')));
      await cubit.send('Hi');
      cubit.clear();
      expect(cubit.state.isEmpty, isTrue);
    });
  });

  test('mock chat finds a seeded memory', () async {
    final source = MockAiChatRemoteDataSource(MockMemoriesRemoteDataSource());
    final answer = await source.ask('When did I go to Dahab?');
    expect(answer.memories.first.id, 'mock-memory-4');
    expect(answer.answer, contains('Dahab with the cousins'));
  });
}
