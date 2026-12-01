import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/networking/api_error.dart';
import '../../../../core/networking/api_result.dart';
import '../../../memories/domain/entities/memory.dart';
import '../../../memories/domain/repositories/memories_repository.dart';
import '../../../places/domain/entities/place.dart';
import '../../../places/domain/repositories/places_repository.dart';

/// One tab of Favourites: loading, loaded, coming soon (server 501) or failed.
class FavouritesTab<T> {
  const FavouritesTab({this.loading = true, this.items = const [], this.comingSoon = false, this.error});

  final bool loading;
  final List<T> items;
  final bool comingSoon;
  final ApiError? error;
}

class FavouritesState {
  const FavouritesState({
    this.memories = const FavouritesTab<Memory>(),
    this.places = const FavouritesTab<SavedPlace>(),
  });

  final FavouritesTab<Memory> memories;
  final FavouritesTab<SavedPlace> places;
}

/// Favourites: starred memories (`GET /memories?favourite=true`, planned on
/// the backend) and starred places (`GET /saved-places?favourite=true`).
class FavouritesCubit extends Cubit<FavouritesState> {
  FavouritesCubit(this._memories, this._places) : super(const FavouritesState());

  final MemoriesRepository _memories;
  final PlacesRepository _places;

  Future<void> load() async {
    emit(const FavouritesState());
    final memoriesFuture = _memories.getPage(limit: 50, favouritesOnly: true);
    final placesFuture = _places.getSavedPlaces(limit: 100, favouritesOnly: true);
    final memories = await memoriesFuture;
    final places = await placesFuture;
    if (isClosed) return;

    emit(FavouritesState(
      memories: switch (memories) {
        // Until the backend supports ?favourite=true, filter on the phone too.
        ApiSuccess(:final data) =>
          FavouritesTab(loading: false, items: data.items.where((m) => m.isFavourite).toList()),
        ApiFailure(:final error) =>
          FavouritesTab(loading: false, comingSoon: error.isNotImplemented, error: error),
      },
      places: switch (places) {
        ApiSuccess(:final data) =>
          FavouritesTab(loading: false, items: data.items.where((p) => p.isFavourite).toList()),
        ApiFailure(:final error) =>
          FavouritesTab(loading: false, comingSoon: error.isNotImplemented, error: error),
      },
    ));
  }
}
