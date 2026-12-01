import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/networking/api_error.dart';
import '../../../../core/networking/api_result.dart';
import '../../../memories/domain/entities/memory.dart';
import '../../../memories/domain/repositories/memories_repository.dart';

enum TimelineStatus { loading, loaded, comingSoon, failure }

/// One month on the timeline ("November 2026 · 2 memories").
class TimelineMonth {
  const TimelineMonth({required this.year, required this.month, required this.memories});

  final int year;
  final int month;
  final List<Memory> memories;
}

class TimelineState {
  const TimelineState({
    this.status = TimelineStatus.loading,
    this.memories = const [],
    this.page = 0,
    this.hasMore = false,
    this.loadingMore = false,
    this.error,
  });

  final TimelineStatus status;
  final List<Memory> memories;
  final int page;
  final bool hasMore;
  final bool loadingMore;
  final ApiError? error;

  /// Memories grouped by month, newest month first (the list is already
  /// sorted newest first by the backend).
  List<TimelineMonth> get months {
    final groups = <TimelineMonth>[];
    for (final memory in memories) {
      final date = memory.memoryDate;
      if (groups.isNotEmpty && groups.last.year == date.year && groups.last.month == date.month) {
        groups.last.memories.add(memory);
      } else {
        groups.add(TimelineMonth(year: date.year, month: date.month, memories: [memory]));
      }
    }
    return groups;
  }

  /// Years for the chips at the top.
  List<int> get years => {for (final m in memories) m.memoryDate.year}.toList();

  TimelineState copyWith({
    TimelineStatus? status,
    List<Memory>? memories,
    int? page,
    bool? hasMore,
    bool? loadingMore,
    ApiError? error,
  }) =>
      TimelineState(
        status: status ?? this.status,
        memories: memories ?? this.memories,
        page: page ?? this.page,
        hasMore: hasMore ?? this.hasMore,
        loadingMore: loadingMore ?? this.loadingMore,
        error: error,
      );
}

/// `GET /memories` page by page (20 at a time), newest first.
class TimelineCubit extends Cubit<TimelineState> {
  TimelineCubit(this._memories) : super(const TimelineState());

  final MemoriesRepository _memories;
  static const int _pageSize = 20;

  Future<void> load() async {
    emit(const TimelineState());
    final result = await _memories.getPage(page: 1, limit: _pageSize);
    if (isClosed) return;
    switch (result) {
      case ApiSuccess(:final data):
        emit(TimelineState(
          status: TimelineStatus.loaded,
          memories: List.of(data.items),
          page: 1,
          hasMore: data.hasMore,
        ));
      case ApiFailure(:final error) when error.isNotImplemented:
        emit(const TimelineState(status: TimelineStatus.comingSoon));
      case ApiFailure(:final error):
        emit(TimelineState(status: TimelineStatus.failure, error: error));
    }
  }

  Future<void> loadMore() async {
    if (!state.hasMore || state.loadingMore || state.status != TimelineStatus.loaded) return;
    emit(state.copyWith(loadingMore: true));
    final result = await _memories.getPage(page: state.page + 1, limit: _pageSize);
    if (isClosed) return;
    switch (result) {
      case ApiSuccess(:final data):
        emit(state.copyWith(
          memories: [...state.memories, ...data.items],
          page: data.page,
          hasMore: data.hasMore,
          loadingMore: false,
        ));
      case ApiFailure():
        emit(state.copyWith(loadingMore: false));
    }
  }
}
