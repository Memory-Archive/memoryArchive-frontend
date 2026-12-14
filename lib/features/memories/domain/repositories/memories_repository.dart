import '../../../../core/media/picked_photo.dart';
import '../../../../core/networking/api_result.dart';
import '../../../../core/networking/paged.dart';
import '../entities/memory.dart';

abstract interface class MemoriesRepository {
  /// `GET /memories` (the user's own memories, newest first by default).
  Future<ApiResult<Paged<Memory>>> getPage({
    int page = 1,
    int limit = 20,
    MemorySort sort = MemorySort.newest,
    String? placeId,
    bool favouritesOnly = false,
  });

  /// Newest memories for Home.
  Future<ApiResult<List<Memory>>> getRecent({int limit = 3});

  /// Memories from this day in earlier years. The backend route is planned
  /// (`GET /memories/on-this-day`), so this returns an empty list for now.
  Future<ApiResult<List<Memory>>> getOnThisDay();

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
