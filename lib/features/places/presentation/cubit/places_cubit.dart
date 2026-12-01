import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/networking/api_error.dart';
import '../../../../core/networking/api_result.dart';
import '../../domain/entities/place.dart';
import '../../domain/repositories/places_repository.dart';

enum PlacesStatus { loading, loaded, comingSoon, failure }

/// All / Visited / Want to visit.
enum PlacesFilter { all, visited, planned }

class PlacesState {
  const PlacesState({
    this.status = PlacesStatus.loading,
    this.places = const [],
    this.filter = PlacesFilter.all,
    this.query = '',
    this.error,
  });

  final PlacesStatus status;
  final List<SavedPlace> places;
  final PlacesFilter filter;
  final String query;
  final ApiError? error;

  int count(PlacesFilter filter) => switch (filter) {
        PlacesFilter.all => places.length,
        PlacesFilter.visited => places.where((p) => p.status == PlaceStatus.visited).length,
        PlacesFilter.planned => places.where((p) => p.status == PlaceStatus.planned).length,
      };

  /// The places shown: filtered by status and by the search box.
  List<SavedPlace> get visible {
    final q = query.trim().toLowerCase();
    return places.where((p) {
      final statusOk = switch (filter) {
        PlacesFilter.all => true,
        PlacesFilter.visited => p.status == PlaceStatus.visited,
        PlacesFilter.planned => p.status == PlaceStatus.planned,
      };
      if (!statusOk) return false;
      if (q.isEmpty) return true;
      return p.name.toLowerCase().contains(q) || (p.place.address?.toLowerCase().contains(q) ?? false);
    }).toList();
  }

  PlacesState copyWith({
    PlacesStatus? status,
    List<SavedPlace>? places,
    PlacesFilter? filter,
    String? query,
    ApiError? error,
  }) =>
      PlacesState(
        status: status ?? this.status,
        places: places ?? this.places,
        filter: filter ?? this.filter,
        query: query ?? this.query,
        error: error,
      );
}

/// Places tab: the user's saved places (`GET /saved-places`, up to 100).
/// Filtering and search happen on the phone, so they're instant.
class PlacesCubit extends Cubit<PlacesState> {
  PlacesCubit(this._places) : super(const PlacesState());

  final PlacesRepository _places;

  Future<void> load() async {
    emit(state.copyWith(status: PlacesStatus.loading));
    final result = await _places.getSavedPlaces(limit: 100);
    if (isClosed) return;
    switch (result) {
      case ApiSuccess(:final data):
        emit(state.copyWith(status: PlacesStatus.loaded, places: data.items));
      case ApiFailure(:final error) when error.isNotImplemented:
        emit(state.copyWith(status: PlacesStatus.comingSoon));
      case ApiFailure(:final error):
        emit(state.copyWith(status: PlacesStatus.failure, error: error));
    }
  }

  void setFilter(PlacesFilter filter) => emit(state.copyWith(filter: filter));

  void search(String query) => emit(state.copyWith(query: query));
}
