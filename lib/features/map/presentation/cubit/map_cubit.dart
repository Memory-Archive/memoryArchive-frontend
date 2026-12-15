import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/map/app_map_config.dart';
import '../../../../core/map/map_start_location.dart';
import '../../../../core/networking/api_error.dart';
import '../../../../core/networking/api_result.dart';
import '../../domain/entities/map_place.dart';
import '../../domain/repositories/map_repository.dart';

enum MapStatus { loading, loaded, empty, failure }

class MapState {
  const MapState({
    this.status = MapStatus.loading,
    this.places = const [],
    this.center = AppMapConfig.fallbackCenter,
    this.error,
  });

  final MapStatus status;
  final List<MapPlace> places;

  /// Where the map opens when there are no markers to fit: the phone's
  /// position, or Cairo.
  final LatLng center;
  final ApiError? error;

  MapState copyWith({MapStatus? status, List<MapPlace>? places, LatLng? center, ApiError? error}) => MapState(
        status: status ?? this.status,
        places: places ?? this.places,
        center: center ?? this.center,
        error: error,
      );
}

/// Map of my places: every saved place as a marker, with its memory count.
class MapCubit extends Cubit<MapState> {
  MapCubit(this._map, this._startLocation) : super(const MapState());

  final MapRepository _map;
  final MapStartLocation _startLocation;

  Future<void> load() async {
    emit(state.copyWith(status: MapStatus.loading));
    final result = await _map.getMapPlaces();
    if (isClosed) return;
    switch (result) {
      case ApiSuccess(:final data) when data.isEmpty:
        // No markers to fit, so open on the phone's position (only if
        // location access was already given), or Cairo.
        final center = await _startLocation.resolve();
        if (isClosed) return;
        emit(state.copyWith(status: MapStatus.empty, places: const [], center: center));
      case ApiSuccess(:final data):
        emit(state.copyWith(status: MapStatus.loaded, places: data));
      case ApiFailure(:final error):
        emit(state.copyWith(status: MapStatus.failure, error: error));
    }
  }
}
