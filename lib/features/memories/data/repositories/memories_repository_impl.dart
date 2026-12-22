import '../../../../core/helpers/date_format.dart';
import '../../../../core/media/picked_photo.dart';
import '../../../../core/networking/api_result.dart';
import '../../../../core/networking/paged.dart';
import '../../../../core/networking/safe_api_call.dart';
import '../../domain/entities/memory.dart';
import '../../domain/entities/memory_search_hit.dart';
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
    String? query,
    DateTime? from,
    DateTime? to,
  }) =>
      safeApiCall(() async {
        final result = await _remote.getPage(
          page: page,
          limit: limit,
          sort: sort.name,
          placeId: placeId,
          favouritesOnly: favouritesOnly,
          query: query,
          from: from == null ? null : AppDateFormat.apiDate(from),
          to: to == null ? null : AppDateFormat.apiDate(to),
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

  /// Sends the phone's local date: the backend's default is today in UTC,
  /// which is still yesterday in Egypt until 2 a.m.
  @override
  Future<ApiResult<List<Memory>>> getOnThisDay() => safeApiCall(() async {
        final items = await _remote.getOnThisDay(AppDateFormat.apiDate(DateTime.now()));
        return [for (final dto in items) dto.toEntity()];
      });

  @override
  Future<ApiResult<List<MemorySearchHit>>> search(String query, {DateTime? from, DateTime? to, int limit = 20}) =>
      safeApiCall(() async {
        final results = await _remote.search(
          query.trim(),
          from: from == null ? null : AppDateFormat.apiDate(from),
          to: to == null ? null : AppDateFormat.apiDate(to),
          limit: limit,
        );
        return [for (final (dto, score) in results) MemorySearchHit(memory: dto.toEntity(), score: score)];
      });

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
