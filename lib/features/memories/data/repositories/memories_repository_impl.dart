import '../../../../core/media/picked_photo.dart';
import '../../../../core/networking/api_result.dart';
import '../../../../core/networking/paged.dart';
import '../../../../core/networking/safe_api_call.dart';
import '../../domain/entities/memory.dart';
import '../../domain/repositories/memories_repository.dart';
import '../data_sources/memories_remote_data_source.dart';
import '../models/memory_dto.dart';

class MemoriesRepositoryImpl implements MemoriesRepository {
  MemoriesRepositoryImpl(this._remote);

  final MemoriesRemoteDataSource _remote;

  @override
  Future<ApiResult<Paged<Memory>>> getPage({
    int page = 1,
    int limit = 20,
    MemorySort sort = MemorySort.newest,
    String? placeId,
    bool favouritesOnly = false,
  }) =>
      safeApiCall(() async {
        final result = await _remote.getPage(
          page: page,
          limit: limit,
          sort: sort.name,
          placeId: placeId,
          favouritesOnly: favouritesOnly,
        );
        return result.map((dto) => dto.toEntity());
      });

  @override
  Future<ApiResult<List<Memory>>> getRecent({int limit = 3}) async {
    final result = await getPage(limit: limit);
    return switch (result) {
      ApiSuccess(:final data) => ApiSuccess(data.items),
      ApiFailure(:final error) => ApiFailure(error),
    };
  }

  /// The backend's `GET /memories/on-this-day` is still planned. Calling it
  /// now would hit `GET /memories/:memoryId` and fail validation, so this
  /// returns nothing until the route exists.
  @override
  Future<ApiResult<List<Memory>>> getOnThisDay() async => const ApiSuccess([]);

  @override
  Future<ApiResult<Memory>> getById(String id) =>
      safeApiCall(() async => (await _remote.getById(id)).toEntity());

  @override
  Future<ApiResult<Memory>> create(MemoryInput input) =>
      safeApiCall(() async => (await _remote.create(memoryInputToJson(input))).toEntity());

  @override
  Future<ApiResult<Memory>> update(String id, MemoryInput input) =>
      safeApiCall(() async => (await _remote.update(id, memoryInputToJson(input))).toEntity());

  @override
  Future<ApiResult<bool>> delete(String id) => safeApiCall(() async {
        await _remote.delete(id);
        return true;
      });

  @override
  Future<ApiResult<bool>> setFavourite(String id, bool isFavourite) => safeApiCall(() async {
        await _remote.setFavourite(id, isFavourite);
        return isFavourite;
      });

  @override
  Future<ApiResult<int>> uploadPhotos(String memoryId, List<PickedPhoto> photos, {bool firstIsCover = false}) async {
    if (photos.isEmpty) return const ApiSuccess(0);
    return safeApiCall(() => _remote.uploadPhotos(memoryId, photos, firstIsCover: firstIsCover));
  }

  @override
  Future<ApiResult<bool>> deletePhoto(String mediaId) => safeApiCall(() async {
        await _remote.deletePhoto(mediaId);
        return true;
      });

  @override
  Future<ApiResult<bool>> setCoverPhoto(String mediaId) => safeApiCall(() async {
        await _remote.setCoverPhoto(mediaId);
        return true;
      });
}
