import 'memory.dart';

/// One result of the semantic memory search (`GET /memories/search`).
class MemorySearchHit {
  const MemorySearchHit({required this.memory, this.score});

  final Memory memory;

  /// How close the memory is in meaning to the query, 0-1 (cosine
  /// similarity, higher is closer). Null if the server didn't say.
  final double? score;

  /// [score] as a whole percentage for the result row ("94%").
  int? get percent => score == null ? null : (score!.clamp(0, 1) * 100).round();
}
