import '../../../../core/media/picked_photo.dart';
import '../../../../core/networking/api_result.dart';
import '../../../../core/networking/paged.dart';
import '../entities/memory.dart';
import '../entities/memory_search_hit.dart';

abstract interface class MemoriesRepository {
  /// `GET /memories` (the user's own memories, newest first by default).
  /// [query] is a keyword search on title and note (`q`, up to 200
  /// characters); [from] / [to] limit the memory date.
  Future<ApiResult<Paged<Memory>>> getPage({
    int page = 1,
    int limit = 20,
    MemorySort sort = MemorySort.newest,
    String? placeId,
    bool favouritesOnly = false,
    String? query,
    DateTime? from,
    DateTime? to,
  });

  /// Newest memories for Home.
  Future<ApiResult<List<Memory>>> getRecent({int limit = 3});

  /// Memories from today's month and day in earlier years, newest first
  /// (`GET /memories/on-this-day`). "Today" is the phone's local date.
  Future<ApiResult<List<Memory>>> getOnThisDay();

  /// Semantic search (`GET /memories/search`): memories that match [query] in
  /// meaning, not just in words, best first. Optional date range.
  Future<ApiResult<List<MemorySearchHit>>> search(String query, {DateTime? from, DateTime? to, int limit = 20});

  /// `GET /memories/:memoryId`
  Future<ApiResult<Memory>> getById(String id);

  /// `POST /memories`
  Future<ApiResult<Memory>> create(MemoryInput input);

  /// `PATCH /memories/:memoryId`
  Future<ApiResult<Memory>> update(String id, MemoryInput input);

  /// `DELETE /memories/:memoryId` (soft delete on the server).
  Future<ApiResult<bool>> delete(String id);

  /// `PATCH /memories/:memoryId` with `{ isFavourite }`.
  Future<ApiResult<bool>> setFavourite(String id, bool isFavourite);

  /// Uploads photos to a saved memory (`POST /memories/:id/media`). With
  /// [firstIsCover] the first photo becomes the cover. Returns how many were saved.
  Future<ApiResult<int>> uploadPhotos(String memoryId, List<PickedPhoto> photos, {bool firstIsCover = false});

  /// Removes one saved photo (`DELETE /media/:mediaId`).
  Future<ApiResult<bool>> deletePhoto(String mediaId);

  /// Makes a saved photo the memory's cover (`PUT /media/:mediaId/cover`).
  Future<ApiResult<bool>> setCoverPhoto(String mediaId);
}
