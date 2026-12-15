import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/networking/api_error.dart';
import '../../../../core/networking/api_result.dart';
import '../../../memories/domain/entities/memory.dart';
import '../../../memories/domain/repositories/memories_repository.dart';
import '../../../places/domain/entities/then_now_pair.dart';
import '../../../places/domain/repositories/places_repository.dart';

sealed class HomeState {
  const HomeState();
}

final class HomeLoading extends HomeState {
  const HomeLoading();
}

/// Today's Then & Now on the home sky, with the saved place it opens.
class HomeThenNow {
  const HomeThenNow({required this.pair, required this.savedPlaceId, required this.placeName});

  final ThenNowPair pair;

  /// `saved_places.id`, for the Then & Now route.
  final String savedPlaceId;
  final String placeName;
}

final class HomeLoaded extends HomeState {
  const HomeLoaded({required this.recent, this.onThisDay, this.thenNow, this.memoriesComingSoon = false});

  final List<Memory> recent;
  final Memory? onThisDay;

  /// A place whose photos are far enough apart for Then & Now, made by the
  /// app like "On this day". Null when no place has one.
  final HomeThenNow? thenNow;

  /// True while the backend's memory endpoints still answer 501.
  final bool memoriesComingSoon;
}

final class HomeFailure extends HomeState {
  const HomeFailure(this.error);

  final ApiError error;
}

class HomeCubit extends Cubit<HomeState> {
  HomeCubit(this._memories, this._places) : super(const HomeLoading());

  final MemoriesRepository _memories;
  final PlacesRepository _places;

  /// The home sky draws every memory as a star, grouped by place, so it
  /// loads the newest 100 (the backend's page limit) instead of 3.
  static const int skyLimit = 100;

  Future<void> load({bool showLoader = true}) async {
    if (showLoader) emit(const HomeLoading());

    final results = await Future.wait([
      _memories.getRecent(limit: skyLimit),
      _memories.getOnThisDay(),
    ]);
    if (isClosed) return;

    final recent = results[0];
    final onThisDay = results[1];

    switch (recent) {
      case ApiFailure(:final error) when error.isNotImplemented:
        emit(const HomeLoaded(recent: [], memoriesComingSoon: true));
      case ApiFailure(:final error):
        emit(HomeFailure(error));
      case ApiSuccess(:final data):
        final today = switch (onThisDay) {
          ApiSuccess(data: final items) when items.isNotEmpty => items.first,
          _ => null,
        };
        emit(HomeLoaded(recent: data, onThisDay: today));
        final thenNow = await _thenNow(data);
        if (isClosed || thenNow == null) return;
        emit(HomeLoaded(recent: data, onThisDay: today, thenNow: thenNow));
    }
  }

  /// Today's Then & Now from the memories on the sky. The route needs the
  /// saved place's id, so it's looked up in the user's saved places.
  Future<HomeThenNow?> _thenNow(List<Memory> memories) async {
    final pair = ThenNowPair.ofTheDay(ThenNowPair.forPlaces(memories), DateTime.now());
    if (pair == null) return null;
    final saved = await _places.getSavedPlaces(limit: 100);
    if (saved case ApiSuccess(:final data)) {
      for (final s in data.items) {
        if (s.place.id == pair.placeId) return HomeThenNow(pair: pair, savedPlaceId: s.id, placeName: s.place.name);
      }
    }
    return null;
  }

  Future<void> refresh() => load(showLoader: false);
}
