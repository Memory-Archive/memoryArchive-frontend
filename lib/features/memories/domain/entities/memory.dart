/// A memory, as screens use it.
class Memory {
  const Memory({
    required this.id,
    required this.title,
    required this.memoryDate,
    this.memoryTime,
    this.description,
    this.placeId,
    this.placeName,
    this.placeAddress,
    this.coverImage,
    this.photos = const [],
    this.photoIds = const [],
    this.photoCount = 0,
    this.isFavourite = false,
    this.visibility = 'private',
    this.tags = const [],
  });

  final String id;
  final String title;

  /// The day it happened (`memory_date`).
  final DateTime memoryDate;

  /// "HH:MM", or null when no time was given.
  final String? memoryTime;
  final String? description;
  final String? placeId;
  final String? placeName;
  final String? placeAddress;

  /// A photo URL from the backend, or an asset path in mock mode.
  final String? coverImage;

  /// All photo URLs, cover first.
  final List<String> photos;

  /// The server ids of [photos], in the same order (empty in mock mode or when
  /// the backend sent none). Edit memory needs them to remove a photo or
  /// change the cover.
  final List<String> photoIds;
  final int photoCount;
  final bool isFavourite;

  /// `private` or `friends` (sharing is semester 2; always private for now).
  final String visibility;
  final List<String> tags;

  bool get hasNote => description != null && description!.trim().isNotEmpty;

  Memory copyWith({bool? isFavourite}) => Memory(
        id: id,
        title: title,
        memoryDate: memoryDate,
        memoryTime: memoryTime,
        description: description,
        placeId: placeId,
        placeName: placeName,
        placeAddress: placeAddress,
        coverImage: coverImage,
        photos: photos,
        photoIds: photoIds,
        photoCount: photoCount,
        isFavourite: isFavourite ?? this.isFavourite,
        visibility: visibility,
        tags: tags,
      );
}

/// What the New memory and Edit memory forms send. The limits are the
/// backend's (`memory.validation.ts`).
class MemoryInput {
  const MemoryInput({
    required this.title,
    required this.memoryDate,
    this.memoryTime,
    this.description,
    this.placeId,
    this.visibility,
  });

  static const int titleMax = 200;
  static const int descriptionMax = 10000;

  final String title;
  final DateTime memoryDate;

  /// "HH:MM" or null.
  final String? memoryTime;
  final String? description;
  final String? placeId;

  /// `private` or `friends`. Sent only when set (New memory sends the
  /// default from Settings → Privacy); null leaves it as it is.
  final String? visibility;
}

enum MemorySort { newest, oldest }
