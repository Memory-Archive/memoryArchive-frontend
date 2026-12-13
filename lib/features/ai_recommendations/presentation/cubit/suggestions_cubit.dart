import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/networking/api_error.dart';
import '../../../../core/networking/api_result.dart';
import '../../domain/entities/place_suggestion.dart';
import '../../domain/repositories/ai_recommendations_repository.dart';

enum SuggestionsStatus { loading, loaded, unavailable, failure }

class SuggestionsState {
  const SuggestionsState({
    this.status = SuggestionsStatus.loading,
    this.suggestions = const [],
    this.saving = const {},
    this.leaving = const {},
    this.ratings = const {},
    this.collapsed = false,
    this.error,
  });

  final SuggestionsStatus status;
  final List<PlaceSuggestion> suggestions;

  /// Ids being saved (their button shows a spinner).
  final Set<String> saving;

  /// Ids saved and fading out before they leave the list.
  final Set<String> leaving;

  /// Stars the user gave, by suggestion id.
  final Map<String, int> ratings;

  /// The user hid the section (for this visit only).
  final bool collapsed;
  final ApiError? error;

  SuggestionsState copyWith({
    SuggestionsStatus? status,
    List<PlaceSuggestion>? suggestions,
    Set<String>? saving,
    Set<String>? leaving,
    Map<String, int>? ratings,
    bool? collapsed,
    ApiError? error,
  }) =>
      SuggestionsState(
        status: status ?? this.status,
        suggestions: suggestions ?? this.suggestions,
        saving: saving ?? this.saving,
        leaving: leaving ?? this.leaving,
        ratings: ratings ?? this.ratings,
        collapsed: collapsed ?? this.collapsed,
        error: error,
      );
}

/// What a save or rating did, for the screen to show as a toast.
class SuggestionOutcome {
  const SuggestionOutcome(this.ok, this.message);

  final bool ok;
  final String message;
}

/// "Suggested for you" on the Places tab (`GET /ai/places/recommendations`).
class SuggestionsCubit extends Cubit<SuggestionsState> {
  SuggestionsCubit(this._repository, {this.leaveDelay = const Duration(milliseconds: 320)})
      : super(const SuggestionsState());

  final AiRecommendationsRepository _repository;

  /// How long a saved card fades before it leaves the list.
  final Duration leaveDelay;

  Future<void> load() async {
    emit(state.copyWith(status: SuggestionsStatus.loading));
    final result = await _repository.getSuggestions();
    if (isClosed) return;
    switch (result) {
      case ApiSuccess(:final data):
        emit(state.copyWith(status: SuggestionsStatus.loaded, suggestions: data, leaving: const {}, saving: const {}));
      case ApiFailure(:final error) when error.isServiceUnavailable:
        emit(state.copyWith(status: SuggestionsStatus.unavailable));
      case ApiFailure(:final error):
        emit(state.copyWith(status: SuggestionsStatus.failure, error: error));
    }
  }

  void toggleCollapsed() => emit(state.copyWith(collapsed: !state.collapsed, error: state.error));

  /// "Save to Want to visit". On success the card fades and leaves the list.
  Future<SuggestionOutcome?> save(PlaceSuggestion suggestion) async {
    final id = suggestion.id;
    if (state.saving.contains(id) || state.leaving.contains(id)) return null;
    emit(state.copyWith(saving: {...state.saving, id}, error: state.error));
    final result = await _repository.saveToWantToVisit(suggestion);
    if (isClosed) return null;
    final saving = {...state.saving}..remove(id);
    final ok = switch (result) {
      ApiSuccess() => true,
      // Already in the user's list: nothing to add, so it can leave too.
      ApiFailure(:final error) => error.type == ApiErrorType.conflict,
    };
    if (!ok) {
      emit(state.copyWith(saving: saving, error: state.error));
      final error = (result as ApiFailure).error;
      return SuggestionOutcome(false, error.isServiceUnavailable ? AppStrings.aiUnavailable : error.message);
    }
    emit(state.copyWith(saving: saving, leaving: {...state.leaving, id}, error: state.error));
    await Future<void>.delayed(leaveDelay);
    if (isClosed) return null;
    emit(state.copyWith(
      suggestions: state.suggestions.where((s) => s.id != id).toList(),
      leaving: {...state.leaving}..remove(id),
      error: state.error,
    ));
    return SuggestionOutcome(
      true,
      result is ApiSuccess ? '${suggestion.name} is on your Want to visit list ✦' : '${suggestion.name} is already in your places',
    );
  }

  /// 1–5 stars. Shown at once; put back if the server says no.
  Future<SuggestionOutcome?> rate(PlaceSuggestion suggestion, int rating) async {
    final id = suggestion.id;
    final previous = state.ratings[id];
    if (previous == rating) return null;
    emit(state.copyWith(ratings: {...state.ratings, id: rating}, error: state.error));
    final result = await _repository.rate(suggestion, rating);
    if (isClosed) return null;
    switch (result) {
      case ApiSuccess():
        return const SuggestionOutcome(true, 'Thanks, suggestions will get better');
      case ApiFailure(:final error):
        final ratings = {...state.ratings};
        if (previous == null) {
          ratings.remove(id);
        } else {
          ratings[id] = previous;
        }
        emit(state.copyWith(ratings: ratings, error: state.error));
        return SuggestionOutcome(false, error.isServiceUnavailable ? AppStrings.aiUnavailable : error.message);
    }
  }
}
