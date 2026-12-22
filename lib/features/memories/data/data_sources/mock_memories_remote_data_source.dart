import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/constants/asset_paths.dart';
import '../../../../core/media/picked_photo.dart';
import '../../../../core/networking/mock_http_error.dart';
import '../../../../core/networking/paged.dart';
import '../models/memory_dto.dart';
import 'memories_remote_data_source.dart';

/// Sample memories for `USE_MOCK=true`, matching the designs. Changes are
/// kept in memory until the app restarts.
class MockMemoriesRemoteDataSource implements MemoriesRemoteDataSource {
  static final DateTime _now = DateTime.now();
  int _nextId = 10;

  final List<MemoryDto> _memories = [
    MemoryDto(
      id: 'mock-memory-1',
      title: 'Corniche at sunset',
      memoryDate: DateTime(_now.year, _now.month, _now.day).subtract(const Duration(days: 14)),
      memoryTime: '17:42',
      description: 'Walked from Stanley Bridge to the Citadel. The sea was louder than the traffic for once.',
      placeId: 'mock-place-2',
      placeName: 'Alexandria Corniche',
      placeAddress: 'Alexandria',
      coverUrl: AssetPaths.sampleMemory1,
      photoUrls: const [AssetPaths.sampleMemory1, AssetPaths.sampleMemory2],
      photoCount: 4,
      isFavourite: true,
    ),
    MemoryDto(
      id: 'mock-memory-2',
      title: "Mum's birthday dinner",
      memoryDate: DateTime(_now.year, _now.month, _now.day).subtract(const Duration(days: 20)),
      description: '"Make a wish, Mama!"',
      placeName: 'Zamalek, Cairo',
    ),
    MemoryDto(
      id: 'mock-memory-3',
      title: 'Last summer swim',
      memoryDate: DateTime(_now.year, _now.month, _now.day).subtract(const Duration(days: 54)),
      placeName: 'Sahel beach',
      coverUrl: AssetPaths.sampleMemory2,
      photoUrls: const [AssetPaths.sampleMemory2],
      photoCount: 6,
    ),
    MemoryDto(
      id: 'mock-memory-4',
      title: 'Dahab with the cousins',
      memoryDate: DateTime(_now.year - 3, _now.month, _now.day),
      memoryTime: '09:00',
      description: 'Lina swore the camp was "basically a hotel". It was a tent. Best trip we ever had.',
      placeId: 'mock-place-1',
      placeName: 'Blue Hole',
      placeAddress: 'Dahab, South Sinai',
      coverUrl: AssetPaths.sampleMemory3,
      photoUrls: const [AssetPaths.sampleMemory3, AssetPaths.sampleMemory1],
      photoCount: 4,
      isFavourite: true,
    ),
    // A second Blue Hole memory, so Then & Now (DAW-53) has photos years apart.
    MemoryDto(
      id: 'mock-memory-5',
      title: 'Back at the Blue Hole',
      memoryDate: DateTime(_now.year, _now.month, _now.day).subtract(const Duration(days: 120)),
      description: 'Same rock, same water. We counted the years on the drive down.',
      placeId: 'mock-place-1',
      placeName: 'Blue Hole',
      placeAddress: 'Dahab, South Sinai',
      coverUrl: AssetPaths.sampleMemory2,
      photoUrls: const [AssetPaths.sampleMemory2],
      photoCount: 1,
    ),
  ];

  @override
  Future<Paged<MemoryDto>> getPage({
    required int page,
    required int limit,
    required String sort,
    String? placeId,
    bool favouritesOnly = false,
    String? query,
    String? from,
    String? to,
  }) async {
    await mockDelay(400);
    var list = _memories.where((m) => placeId == null || m.placeId == placeId);
    if (favouritesOnly) list = list.where((m) => m.isFavourite);
    // Like the backend's `q`: the text appears in the title or the note.
    final q = query?.trim().toLowerCase();
    if (q != null && q.isNotEmpty) {
      list = list.where((m) => m.title.toLowerCase().contains(q) || (m.description ?? '').toLowerCase().contains(q));
    }
    final fromDate = from == null ? null : DateTime.parse(from);
    final toDate = to == null ? null : DateTime.parse(to);
    if (fromDate != null) list = list.where((m) => !m.memoryDate.isBefore(fromDate));
    if (toDate != null) list = list.where((m) => !m.memoryDate.isAfter(toDate));
    final sorted = list.toList()
      ..sort((a, b) => sort == 'oldest'
          ? a.memoryDate.compareTo(b.memoryDate)
          : b.memoryDate.compareTo(a.memoryDate));
    final start = (page - 1) * limit;
    final items = sorted.skip(start).take(limit).toList();
    return Paged(
      items: items,
      page: page,
      totalPages: (sorted.length / limit).ceil(),
      total: sorted.length,
    );
  }

  /// Same month and day as [date], in an earlier year, newest first, like the
  /// backend. "Dahab with the cousins" is from this day 3 years ago.
  @override
  Future<List<MemoryDto>> getOnThisDay(String date) async {
    await mockDelay(300);
    final today = DateTime.parse(date);
    return _memories
        .where((m) => m.memoryDate.month == today.month && m.memoryDate.day == today.day && m.memoryDate.year < today.year)
        .toList()
      ..sort((a, b) => b.memoryDate.compareTo(a.memoryDate));
  }

  /// `USE_MOCK=true`: a word match over title, note and place stands in for
  /// the AI's meaning match. The score goes from .80 to .97 with the share of
  /// words found.
  @override
  Future<List<(MemoryDto, double?)>> search(String query, {String? from, String? to, int limit = 20}) async {
    await mockDelay(500);
    final words = query
        .toLowerCase()
        .split(RegExp(r'[^a-z0-9\u0600-\u06FF]+'))
        .where((w) => w.length >= 3 && !_searchIgnored.contains(w))
        .toSet();
    if (words.isEmpty) return const [];
    final fromDate = from == null ? null : DateTime.parse(from);
    final toDate = to == null ? null : DateTime.parse(to);
    final hits = <(MemoryDto, double?)>[];
    for (final m in _memories) {
      if (fromDate != null && m.memoryDate.isBefore(fromDate)) continue;
      if (toDate != null && m.memoryDate.isAfter(toDate)) continue;
      final text = [m.title, m.description, m.placeName, m.placeAddress, ...m.tags].whereType<String>().join(' ').toLowerCase();
      final found = words.where(text.contains).length;
      if (found > 0) hits.add((m, .80 + .17 * found / words.length));
    }
    hits.sort((a, b) => b.$2!.compareTo(a.$2!));
    return hits.take(limit).toList();
  }

  static const Set<String> _searchIgnored = {
    'the', 'and', 'with', 'when', 'where', 'what', 'was', 'were', 'did', 'that', 'this', 'from', 'for', 'our', 'all',
    'memories', 'memory', 'times', 'time', 'some', 'like', 'felt', 'feel',
  };

  @override
  Future<MemoryDto> getById(String id) async {
    await mockDelay(300);
    return _memories.firstWhere(
      (m) => m.id == id,
      orElse: () => throw mockHttpError(ApiEndpoints.memory(id), 404, {'message': 'Memory not found'}),
    );
  }

  @override
  Future<MemoryDto> create(Map<String, dynamic> body) async {
    await mockDelay();
    final memory = _fromBody('mock-memory-${_nextId++}', body);
    _memories.add(memory);
    return memory;
  }

  @override
  Future<MemoryDto> update(String id, Map<String, dynamic> body) async {
    await mockDelay();
    final index = _memories.indexWhere((m) => m.id == id);
    if (index < 0) throw mockHttpError(ApiEndpoints.memory(id), 404, {'message': 'Memory not found'});
    final old = _memories[index];
    final updated = _fromBody(id, body, old: old);
    _memories[index] = updated;
    return updated;
  }

  @override
  Future<void> delete(String id) async {
    await mockDelay(300);
    _memories.removeWhere((m) => m.id == id);
  }

  @override
  Future<void> setFavourite(String id, bool isFavourite) async {
    await mockDelay(200);
    final index = _memories.indexWhere((m) => m.id == id);
    if (index < 0) return;
    final m = _memories[index];
    _memories[index] = MemoryDto(
      id: m.id,
      title: m.title,
      memoryDate: m.memoryDate,
      memoryTime: m.memoryTime,
      description: m.description,
      placeId: m.placeId,
      placeName: m.placeName,
      placeAddress: m.placeAddress,
      coverUrl: m.coverUrl,
      photoUrls: m.photoUrls,
      photoCount: m.photoCount,
      isFavourite: isFavourite,
    );
  }

  MemoryDto _fromBody(String id, Map<String, dynamic> body, {MemoryDto? old}) {
    final time = body['memoryTime'] as String?;
    return MemoryDto.fromJson({
      'id': id,
      'title': body['title'],
      'description': body['description'],
      'memoryDate': body['memoryDate'],
      'memoryTime': time,
      'placeId': body['placeId'],
      'placeName': body['placeId'] == old?.placeId ? old?.placeName : null,
      'isFavourite': old?.isFavourite ?? false,
      'visibility': body['visibility'] ?? old?.visibility ?? 'private',
    });
  }

  /// Mock mode has nowhere to store files: it accepts the photos and keeps
  /// the memory's sample pictures.
  @override
  Future<int> uploadPhotos(String memoryId, List<PickedPhoto> photos, {bool firstIsCover = false}) async {
    await mockDelay(400);
    return photos.length;
  }

  @override
  Future<void> deletePhoto(String mediaId) => mockDelay(200);

  @override
  Future<void> setCoverPhoto(String mediaId) => mockDelay(200);
}
