import '../../../../core/networking/api_result.dart';
import '../entities/map_place.dart';

abstract interface class MapRepository {
  /// Every saved place (`GET /saved-places`, all pages), each with the number
  /// of the user's memories there (`GET /memories`, all pages).
  ///
  /// Memories at places the user hasn't saved are left out: the app only
  /// knows the position of saved places.
  Future<ApiResult<List<MapPlace>>> getMapPlaces();
}
