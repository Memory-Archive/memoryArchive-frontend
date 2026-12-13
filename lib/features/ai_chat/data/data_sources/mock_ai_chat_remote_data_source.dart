import '../../../../core/helpers/date_format.dart';
import '../../../../core/networking/mock_http_error.dart';
import '../../../memories/data/data_sources/memories_remote_data_source.dart';
import '../../../memories/data/models/memory_dto.dart';
import '../../domain/entities/chat.dart';
import 'ai_chat_remote_data_source.dart';

/// `USE_MOCK=true`: answers from the mock memories with a simple word
/// match, so the chat can be tried without the AI service.
class MockAiChatRemoteDataSource implements AiChatRemoteDataSource {
  MockAiChatRemoteDataSource(this._memories);

  final MemoriesRemoteDataSource _memories;

  static const Set<String> _ignored = {
    'the', 'and', 'did', 'was', 'were', 'what', 'when', 'where', 'who', 'how', 'why', 'with', 'about',
    'any', 'show', 'tell', 'that', 'this', 'from', 'have', 'had', 'for', 'our', 'your', 'you', 'all',
    'memories', 'memory', 'time', 'times', 'last', 'ever', 'go', 'went', 'there', 'some', 'are',
  };

  @override
  Future<ChatAnswer> ask(String message) async {
    await mockDelay(900);
    final page = await _memories.getPage(page: 1, limit: 100, sort: 'newest');
    final words = message
        .toLowerCase()
        .split(RegExp(r"[^a-z0-9؀-ۿ']+"))
        .map((w) => w.replaceAll("'s", '').replaceAll("'", ''))
        .where((w) => w.length >= 3 && !_ignored.contains(w))
        .toSet();

    final scored = <(MemoryDto, int)>[];
    for (final memory in page.items) {
      final text = [memory.title, memory.description, memory.placeName, memory.placeAddress]
          .whereType<String>()
          .join(' ')
          .toLowerCase();
      final score = words.where(text.contains).length;
      if (score > 0) scored.add((memory, score));
    }
    scored.sort((a, b) => b.$2.compareTo(a.$2));
    final hits = [for (final (memory, _) in scored.take(3)) memory];

    if (hits.isEmpty) {
      return const ChatAnswer(
        answer: "I couldn't find a memory about that. Try asking about a place, a person or a trip.",
      );
    }
    final best = hits.first;
    final where = best.placeName == null ? '' : ' at ${best.placeName}';
    final note = (best.description?.trim().isNotEmpty ?? false) ? ' You wrote: ${best.description!.trim()}' : '';
    final more = hits.length > 1 ? ' I found ${hits.length - 1} more that might fit.' : '';
    return ChatAnswer(
      answer: 'The closest memory is “${best.title}”$where on ${AppDateFormat.fullDate(best.memoryDate)}.$note$more',
      memories: [
        for (final m in hits)
          ChatMemory(id: m.id, title: m.title, memoryDate: m.memoryDate, placeName: m.placeName, coverImage: m.coverUrl),
      ],
    );
  }
}
