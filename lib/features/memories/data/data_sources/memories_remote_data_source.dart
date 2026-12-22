import 'package:dio/dio.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/media/picked_photo.dart';
import '../../../../core/networking/json_helpers.dart';
import '../../../../core/networking/paged.dart';
import '../models/memory_dto.dart';

/// The backend's memory routes. A 501 (route not built) becomes a "coming
/// soon" state in the repository.
abstract interface class MemoriesRemoteDataSource {
  /// `GET /memories`. [query] is the keyword search on title and note (`q`,
  /// 1-200 characters); [from] / [to] are `YYYY-MM-DD`.
  Future<Paged<MemoryDto>> getPage({
    required int page,
    required int limit,
    required String sort,
    String? placeId,
    bool favouritesOnly = false,
    String? query,
    String? from,
    String? to,
  });

  Future<MemoryDto> getById(String id);

  /// `GET /memories/on-this-day?date=` with [date] as `YYYY-MM-DD`: the
  /// user's memories from this month and day in earlier years, newest first.
  Future<List<MemoryDto>> getOnThisDay(String date);

  /// `GET /memories/search`: the user's own memories closest in meaning to
  /// [query], best first, each with its score. [from] / [to] are
  /// `YYYY-MM-DD`.
  Future<List<(MemoryDto, double?)>> search(String query, {String? from, String? to, int limit = 20});

  Future<MemoryDto> create(Map<String, dynamic> body);

  Future<MemoryDto> update(String id, Map<String, dynamic> body);

  Future<void> delete(String id);

  Future<void> setFavourite(String id, bool isFavourite);

  /// Uploads [photos] to a saved memory, in order. With [firstIsCover] the
  /// first photo becomes the memory's cover. Returns how many were saved.
  Future<int> uploadPhotos(String memoryId, List<PickedPhoto> photos, {bool firstIsCover = false});

  /// `DELETE /media/:mediaId`: removes one saved photo.
  Future<void> deletePhoto(String mediaId);

  /// `PUT /media/:mediaId/cover`: makes a saved photo the memory's cover.
  Future<void> setCoverPhoto(String mediaId);
}

class MemoriesRemoteDataSourceImpl implements MemoriesRemoteDataSource {
  MemoriesRemoteDataSourceImpl(this._dio);

  final Dio _dio;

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
    final response = await _dio.get<dynamic>(
      ApiEndpoints.memories,
      queryParameters: {
        'page': page,
        'limit': limit,
        'sort': sort,
        'placeId': ?placeId,
        'q': ?query,
        'from': ?from,
        'to': ?to,

        if (favouritesOnly) 'favourite': 'true',
      },
    );
    return parseMemoryPage(unwrapData(response.data));
  }

  @override
  Future<MemoryDto> getById(String id) async {
    final response = await _dio.get<dynamic>(ApiEndpoints.memory(id));
    return parseMemory(unwrapData(response.data));
  }

  @override
  Future<List<MemoryDto>> getOnThisDay(String date) async {
    final response = await _dio.get<dynamic>(ApiEndpoints.memoriesOnThisDay, queryParameters: {'date': date});
    return parseMemoryPage(unwrapData(response.data)).items;
  }

  @override
  Future<List<(MemoryDto, double?)>> search(String query, {String? from, String? to, int limit = 20}) async {
    final response = await _dio.get<dynamic>(
      ApiEndpoints.memoriesSearch,
      queryParameters: {'q': query, 'from': ?from, 'to': ?to, 'limit': limit},
    );
    return parseMemorySearch(unwrapData(response.data));
  }

  @override
  Future<MemoryDto> create(Map<String, dynamic> body) async {
    final response = await _dio.post<dynamic>(ApiEndpoints.memories, data: body);
    return parseMemory(unwrapData(response.data));
  }

  @override
  Future<MemoryDto> update(String id, Map<String, dynamic> body) async {
    final response = await _dio.patch<dynamic>(ApiEndpoints.memory(id), data: body);
    return parseMemory(unwrapData(response.data));
  }

  @override
  Future<void> delete(String id) => _dio.delete<dynamic>(ApiEndpoints.memory(id));

  @override
  Future<void> setFavourite(String id, bool isFavourite) => isFavourite
      ? _dio.post<dynamic>(ApiEndpoints.memoryFavourite(id))
      : _dio.delete<dynamic>(ApiEndpoints.memoryFavourite(id));

  @override
  Future<int> uploadPhotos(String memoryId, List<PickedPhoto> photos, {bool firstIsCover = false}) async {
    final form = FormData();
    for (final photo in photos) {
      form.files.add(MapEntry(
        'photo',
        MultipartFile.fromBytes(
          photo.bytes,
          filename: photo.name,
          contentType: DioMediaType.parse(photo.mimeType),
        ),
      ));
    }
    if (firstIsCover) form.fields.add(const MapEntry('isCover', 'true'));
    await _dio.post<dynamic>(ApiEndpoints.memoryMedia(memoryId), data: form);
    return photos.length;
  }

  @override
  Future<void> deletePhoto(String mediaId) => _dio.delete<dynamic>(ApiEndpoints.media(mediaId));

  @override
  Future<void> setCoverPhoto(String mediaId) => _dio.put<dynamic>(ApiEndpoints.mediaCover(mediaId));
}
