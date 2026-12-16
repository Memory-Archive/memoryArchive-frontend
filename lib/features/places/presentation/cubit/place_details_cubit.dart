import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/networking/api_error.dart';
import '../../../../core/networking/api_result.dart';
import '../../../memories/domain/entities/memory.dart';
import '../../../memories/domain/repositories/memories_repository.dart';
import '../../domain/entities/place.dart';
import '../../domain/repositories/places_repository.dart';

sealed class PlaceDetailsState {
  const PlaceDetailsState();
}

final class PlaceDetailsLoading extends PlaceDetailsState {
  const PlaceDetailsLoading();
}

final class PlaceDetailsLoaded extends PlaceDetailsState {
  const PlaceDetailsLoaded({
    required this.savedPlace,
    this.memories = const [],
    this.memoryCount,
    this.message,
    this.removed = false,
  });

  final SavedPlace savedPlace;

  /// Newest memories here (up to 6).
  final List<Memory> memories;

  /// Null while memories can't be loaded yet (server 501).
  final int? memoryCount;
  final String? message;
  final bool removed;

  PlaceDetailsLoaded copyWith({SavedPlace? savedPlace, String? message, bool? removed}) => PlaceDetailsLoaded(
        savedPlace: savedPlace ?? this.savedPlace,
        memories: memories,
        memoryCount: memoryCount,
        message: message,
        removed: removed ?? this.removed,
      );
}

final class PlaceDetailsFailure extends PlaceDetailsState {
  const PlaceDetailsFailure(this.error);

  final ApiError error;
}

/// `GET /saved-places/:id`, plus `GET /memories?placeId=` for "Memories here".
class PlaceDetailsCubit extends Cubit<PlaceDetailsState> {
  PlaceDetailsCubit(this._places, this._memories, this.savedPlaceId) : super(const PlaceDetailsLoading());

  final PlacesRepository _places;
  final MemoriesRepository _memories;
  final String savedPlaceId;

  /// How many of this place's memories the constellation shows.
  static const int constellationLimit = 30;

  Future<void> load() async {
    emit(const PlaceDetailsLoading());
    final result = await _places.getSavedPlace(savedPlaceId);
    if (isClosed) return;
    switch (result) {
      case ApiFailure(:final error):
        emit(PlaceDetailsFailure(error));
      case ApiSuccess(:final data):
        emit(PlaceDetailsLoaded(savedPlace: data));
        // Up to 30: each memory is a star in the place's constellation.
        final memories = await _memories.getPage(limit: constellationLimit, placeId: data.place.id);
        if (isClosed) return;
        if (memories case ApiSuccess(data: final page)) {
          emit(PlaceDetailsLoaded(savedPlace: data, memories: page.items, memoryCount: page.total));
        }
    }
  }

  Future<void> toggleFavourite() async {
    final current = state;
    if (current is! PlaceDetailsLoaded) return;
    final next = !current.savedPlace.isFavourite;
    emit(current.copyWith(savedPlace: current.savedPlace.copyWith(isFavourite: next)));
    final result = await _places.setFavourite(savedPlaceId, next);
    if (isClosed) return;
    if (result case ApiFailure(:final error)) {
      emit(current.copyWith(message: error.message));
    }
  }

  /// The cover upload succeeded: show the new cover straight away, keeping
  /// the memories already loaded.
  void coverUpdated(SavedPlace updated) {
    final current = state;
    if (current is! PlaceDetailsLoaded || updated.id != savedPlaceId) return;
    final saved = current.savedPlace;
    // copyWith can't clear a field, so a removed cover builds the place again.
    emit(current.copyWith(
      savedPlace: updated.coverUrl != null
          ? saved.copyWith(coverUrl: updated.coverUrl)
          : SavedPlace(
              id: saved.id,
              place: saved.place,
              status: saved.status,
              notes: saved.notes,
              targetDate: saved.targetDate,
              isFavourite: saved.isFavourite,
              createdAt: saved.createdAt,
            ),
    ));
  }

  Future<void> remove() async {
    final current = state;
    if (current is! PlaceDetailsLoaded) return;
    final result = await _places.removeSavedPlace(savedPlaceId);
    if (isClosed) return;
    switch (result) {
      case ApiSuccess():
        emit(current.copyWith(removed: true));
      case ApiFailure(:final error):
        emit(current.copyWith(message: error.message));
    }
  }
}
