import '../../../../core/helpers/date_format.dart';
import '../../../../core/networking/json_helpers.dart';
import '../../../../core/networking/paged.dart';
import '../../domain/entities/memory.dart';

/// A memory as the backend returns it (TypeORM entity, camelCase):
/// `id, title, description, memoryDate ("YYYY-MM-DD"), memoryTime
/// ("HH:MM:SS"), placeId, place {name, address}, isFavourite, visibility,
/// tags [{name}]`. snake_case keys are accepted too.
class MemoryDto {
  const MemoryDto({
    required this.id,
    required this.title,
    required this.memoryDate,
    this.memoryTime,
    this.description,
    this.placeId,
    this.placeName,
    this.placeAddress,
    this.coverUrl,
    this.photoUrls = const [],
    this.photoIds = const [],
    this.photoCount = 0,
    this.isFavourite = false,
    this.visibility = 'private',
    this.tags = const [],
  });

  factory MemoryDto.fromJson(Map<String, dynamic> json) {
    final date = readDate(json, const ['memoryDate', 'memory_date']);
    if (date == null) throw DtoParsingException('MemoryDto: missing "memoryDate"');

    String? placeName = readString(json, const ['placeName', 'place_name']);
    String? placeAddress;
    final place = json['place'];
    if (place is Map) {
      final placeJson = asJsonMap(place, 'MemoryDto.place');
      placeName ??= readString(placeJson, const ['name']);
      placeAddress = readString(placeJson, const ['address']);
    }

    // Photos: `media` (or `mediaAssets`) items with a `url`, if the backend
    // sends them. Without file upload on the server there are none yet.
    final photoUrls = <String>[];
    final photoIds = <String>[];
    String? cover = readString(json, const ['coverUrl', 'cover_url']);
    final media = json['media'] ?? json['mediaAssets'];
    if (media is List) {
      for (final item in media) {
        if (item is! Map) continue;
        final itemJson = asJsonMap(item, 'MemoryDto.media');
        final url = readString(itemJson, const ['secureUrl', 'secure_url', 'url', 'fileUrl', 'file_url']);
        if (url == null) continue;
        final id = readString(itemJson, const ['id']) ?? '';
        if (readBool(itemJson, const ['isCover', 'is_cover'])) {
          cover ??= url;
          photoUrls.insert(0, url);
          photoIds.insert(0, id);
        } else {
          photoUrls.add(url);
          photoIds.add(id);
        }
      }
    }
    cover ??= photoUrls.isEmpty ? null : photoUrls.first;

    final tags = <String>[];
    final rawTags = json['tags'];
    if (rawTags is List) {
      for (final tag in rawTags) {
        if (tag is Map) {
          final name = readString(asJsonMap(tag, 'MemoryDto.tag'), const ['name']);
          if (name != null) tags.add(name);
        } else if (tag is String) {
          tags.add(tag);
        }
      }
    }

    final rawTime = readString(json, const ['memoryTime', 'memory_time']);
    return MemoryDto(
      id: readRequiredString(json, const ['id'], 'MemoryDto'),
      title: readRequiredString(json, const ['title'], 'MemoryDto'),
      memoryDate: DateTime(date.year, date.month, date.day),
      memoryTime: rawTime == null || rawTime.length < 5 ? null : rawTime.substring(0, 5),
      description: readString(json, const ['description']),
      placeId: readString(json, const ['placeId', 'place_id']),
      placeName: placeName,
      placeAddress: placeAddress,
      coverUrl: cover,
      photoUrls: photoUrls,
      // Only kept when every photo has an id, so the two lists always line up.
      photoIds: photoIds.contains('') ? const [] : photoIds,
      photoCount: readInt(json, const ['photoCount', 'photo_count']) ?? photoUrls.length,
      isFavourite: readBool(json, const ['isFavourite', 'is_favourite']),
      visibility: readString(json, const ['visibility']) ?? 'private',
      tags: tags,
    );
  }

  final String id;
  final String title;
  final DateTime memoryDate;
  final String? memoryTime;
  final String? description;
  final String? placeId;
  final String? placeName;
  final String? placeAddress;
  final String? coverUrl;
  final List<String> photoUrls;
  final List<String> photoIds;
  final int photoCount;
  final bool isFavourite;
  final String visibility;
  final List<String> tags;

  Memory toEntity() => Memory(
        id: id,
        title: title,
        memoryDate: memoryDate,
        memoryTime: memoryTime,
        description: description,
        placeId: placeId,
        placeName: placeName,
        placeAddress: placeAddress,
        coverImage: coverUrl,
        photos: photoUrls,
        photoIds: photoIds,
        photoCount: photoCount,
        isFavourite: isFavourite,
        visibility: visibility,
        tags: tags,
      );
}

/// The body for `POST /memories` and `PATCH /memories/:id`.
/// Dates go as "YYYY-MM-DD" and times as "HH:MM:SS", as the backend's zod
/// rules expect. Empty optional fields are sent as null so an edit can clear
/// them.
Map<String, dynamic> memoryInputToJson(MemoryInput input) => {
      'title': input.title.trim(),
      'memoryDate': AppDateFormat.apiDate(input.memoryDate),
      'memoryTime': input.memoryTime == null ? null : '${input.memoryTime}:00',
      'description': (input.description?.trim().isEmpty ?? true) ? null : input.description!.trim(),
      'placeId': input.placeId,
      if (input.visibility != null) 'visibility': input.visibility,
    };

Paged<MemoryDto> parseMemoryPage(Object? data) => parsePaged(data, MemoryDto.fromJson, 'memories');

/// Reads `GET /memories/search`: `{ items: [...] }` (no `meta`), each item a
/// memory plus its `score`.
List<(MemoryDto, double?)> parseMemorySearch(Object? data) {
  final list = data is Map ? asJsonMap(data, 'search')['items'] : data;
  return [
    for (final item in asJsonList(list, 'search.items'))
      (MemoryDto.fromJson(asJsonMap(item, 'search item')), readDouble(asJsonMap(item, 'search item'), const ['score'])),
  ];
}

MemoryDto parseMemory(Object? data) => MemoryDto.fromJson(unwrapObject(data, 'memory', 'memory'));
