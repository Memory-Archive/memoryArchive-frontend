import '../../../../core/networking/json_helpers.dart';
import '../../domain/entities/chat.dart';

/// Reads the `data` of `POST /ai/chat`.
///
/// The backend route isn't built yet, so this accepts the likely shapes:
/// ```json
/// { "answer": "You went to Dahab in 2023 …",
///   "memories": [{ "id": "…", "title": "…", "memoryDate": "2023-11-15",
///                  "place": { "name": "Blue Hole" }, "coverUrl": "…" }] }
/// ```
/// `reply` / `text` are accepted for the answer, and `sources` /
/// `usedMemories` for the list. Memories without an id are skipped.
ChatAnswer parseChatAnswer(Object? data) {
  final json = asJsonMap(data, 'chat answer');
  final answer = readString(json, const ['answer', 'reply', 'text', 'content'])?.trim();
  if (answer == null || answer.isEmpty) {
    throw DtoParsingException('chat answer: missing "answer"');
  }
  final rawMemories = json['memories'] ?? json['sources'] ?? json['usedMemories'] ?? json['used_memories'];
  final memories = <ChatMemory>[];
  if (rawMemories is List) {
    for (final item in rawMemories) {
      if (item is! Map) continue;
      final memory = _parseMemory(asJsonMap(item, 'chat answer memory'));
      if (memory != null) memories.add(memory);
    }
  }
  return ChatAnswer(answer: answer, memories: memories);
}

ChatMemory? _parseMemory(Map<String, dynamic> json) {
  final id = readString(json, const ['id', 'memoryId', 'memory_id']);
  if (id == null || id.isEmpty) return null;
  var placeName = readString(json, const ['placeName', 'place_name']);
  final place = json['place'];
  if (placeName == null && place is Map) {
    placeName = readString(asJsonMap(place, 'chat answer memory place'), const ['name']);
  }
  final title = readString(json, const ['title'])?.trim();
  return ChatMemory(
    id: id,
    title: (title == null || title.isEmpty) ? 'A memory' : title,
    memoryDate: readDate(json, const ['memoryDate', 'memory_date', 'date']),
    placeName: placeName,
    coverImage: readString(json, const ['coverUrl', 'cover_url', 'coverImage']),
  );
}
