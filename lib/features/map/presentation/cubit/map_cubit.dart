import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/networking/api_error.dart';
import '../../../../core/networking/api_result.dart';
import '../../domain/entities/map_place.dart';
import '../../domain/repositories/map_repository.dart';

enum MapStatus { loading, loaded, empty, failure }

class MapState {
  const MapState({
    this.status = MapStatus.loading,
    this.places = const [],
    this.error,
  });

  final MapStatus status;
  final List<MapPlace> places;
  final ApiError? error;

  MapState copyWith({MapStatus? status, List<MapPlace>? places, ApiError? error}) => MapState(
        status: status ?? this.status,
        places: places ?? this.places,
        error: error,
      );
}

/// Map of my places: every saved place as a marker, with its memory count.
class MapCubit extends Cubit<MapState> {
  MapCubit(this._map) : super(const MapState());

  final MapRepository _map;

  Future<void> load() async {
    emit(state.copyWith(status: MapStatus.loading));
    final result = await _map.getMapPlaces();
    if (isClosed) return;
    switch (result) {
      case ApiSuccess(:final data) when data.isEmpty:
        emit(state.copyWith(status: MapStatus.empty, places: const []));
      case ApiSuccess(:final data):
        emit(state.copyWith(status: MapStatus.loaded, places: data));
      case ApiFailure(:final error):
        emit(state.copyWith(status: MapStatus.failure, error: error));
    }
  }
}
