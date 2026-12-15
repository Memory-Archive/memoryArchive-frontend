import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/networking/api_result.dart';
import '../../../memories/domain/entities/memory_search_hit.dart';
import '../../../memories/domain/repositories/memories_repository.dart';

enum MemorySearchStatus {
  /// Nothing typed: the Timeline shows as usual.
  idle,
  searching,
  results,
  failure,
}

class MemorySearchState {
  const MemorySearchState({
    this.status = MemorySearchStatus.idle,
    this.query = '',
    this.year,
    this.hits = const [],
    this.error,
  });

  final MemorySearchStatus status;
  final String query;

  /// Only memories from this year; null is "Any time".
  final int? year;
  final List<MemorySearchHit> hits;
  final String? error;

  /// The results panel replaces the Timeline while there's a query.
  bool get active => query.trim().isNotEmpty;

  /// Words of the query, for highlighting them in the results (not "the",
  /// "with" and other small words).
  List<String> get words => query
      .toLowerCase()
      .split(RegExp(r"[^\p{L}\p{N}']+", unicode: true))
      .where((w) => w.length >= 3 && !_smallWords.contains(w))
      .toList();

  static const Set<String> _smallWords = {
    'the', 'and', 'with', 'for', 'from', 'that', 'this', 'was', 'were', 'when', 'where', 'what', 'who', 'our',
    'all', 'any', 'are', 'did', 'had', 'has', 'have', 'into', 'like', 'some', 'there', 'then', 'they', 'you', 'your',
  };

  MemorySearchState copyWith({
    MemorySearchStatus? status,
    String? query,
    int? Function()? year,
    List<MemorySearchHit>? hits,
    String? error,
  }) =>
      MemorySearchState(
        status: status ?? this.status,
        query: query ?? this.query,
        year: year == null ? this.year : year(),
        hits: hits ?? this.hits,
        error: error,
      );
}

/// Semantic memory search on the Timeline (`GET /memories/search`). Searches
/// a moment after the user stops typing, so a sentence is one request (the
/// server allows 30 a minute).
class MemorySearchCubit extends Cubit<MemorySearchState> {
  MemorySearchCubit(this._memories, {this.debounce = const Duration(milliseconds: 450)})
      : super(const MemorySearchState());

  final MemoriesRepository _memories;
  final Duration debounce;

  static const int minLength = 2;
  static const int maxLength = 500;

  Timer? _timer;

  /// Counts requests, so an older answer never replaces a newer one.
  int _request = 0;

  /// The search box changed.
  void type(String text) {
    _timer?.cancel();
    final query = text.length > maxLength ? text.substring(0, maxLength) : text;
    if (query.trim().length < minLength) {
      _request++;
      emit(MemorySearchState(year: state.year, query: query));
      return;
    }
    emit(state.copyWith(query: query, status: MemorySearchStatus.searching, error: state.error));
    _timer = Timer(debounce, _run);
  }

  /// Enter on the keyboard: search now.
  void submit() {
    _timer?.cancel();
    if (state.query.trim().length >= minLength) _run();
  }

  /// A year chip; null is "Any time".
  void setYear(int? year) {
    if (year == state.year) return;
    emit(state.copyWith(year: () => year, error: state.error));
    if (state.query.trim().length >= minLength) {
      _timer?.cancel();
      emit(state.copyWith(status: MemorySearchStatus.searching));
      _run();
    }
  }

  /// "Try again" after a failure.
  void retry() => submit();

  /// Cancel: back to the Timeline.
  void clear() {
    _timer?.cancel();
    _request++;
    emit(const MemorySearchState());
  }

  Future<void> _run() async {
    final id = ++_request;
    final year = state.year;
    final result = await _memories.search(
      state.query,
      from: year == null ? null : DateTime(year),
      to: year == null ? null : DateTime(year, 12, 31),
    );
    if (isClosed || id != _request) return;
    switch (result) {
      case ApiSuccess(:final data):
        emit(state.copyWith(status: MemorySearchStatus.results, hits: data));
      case ApiFailure(:final error):
        emit(state.copyWith(
          status: MemorySearchStatus.failure,
          hits: const [],
          error: error.isServiceUnavailable ? AppStrings.aiUnavailable : error.message,
        ));
    }
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    return super.close();
  }
}
