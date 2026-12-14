import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/networking/api_error.dart';
import '../../../../core/networking/api_result.dart';
import '../../domain/entities/memory.dart';
import '../../domain/repositories/memories_repository.dart';

sealed class MemoryDetailsState {
  const MemoryDetailsState();
}

final class MemoryDetailsLoading extends MemoryDetailsState {
  const MemoryDetailsLoading();
}

final class MemoryDetailsLoaded extends MemoryDetailsState {
  const MemoryDetailsLoaded(this.memory, {this.busy = false, this.message});

  final Memory memory;

  /// True while starring or deleting.
  final bool busy;

  /// One-off message for a snack bar ("Couldn't update favourites").
  final String? message;
}

final class MemoryDetailsDeleted extends MemoryDetailsState {
  const MemoryDetailsDeleted();
}

final class MemoryDetailsFailure extends MemoryDetailsState {
  const MemoryDetailsFailure(this.error);

  final ApiError error;
}

class MemoryDetailsCubit extends Cubit<MemoryDetailsState> {
  MemoryDetailsCubit(this._memories, this.memoryId) : super(const MemoryDetailsLoading());

  final MemoriesRepository _memories;
  final String memoryId;

  Future<void> load() async {
    emit(const MemoryDetailsLoading());
    final result = await _memories.getById(memoryId);
    if (isClosed) return;
    emit(switch (result) {
      ApiSuccess(:final data) => MemoryDetailsLoaded(data),
      ApiFailure(:final error) => MemoryDetailsFailure(error),
    });
  }

  Future<void> toggleFavourite() async {
    final current = state;
    if (current is! MemoryDetailsLoaded || current.busy) return;
    final memory = current.memory;
    final next = !memory.isFavourite;
    // Show the change right away and undo it if the server says no.
    emit(MemoryDetailsLoaded(memory.copyWith(isFavourite: next), busy: true));
    final result = await _memories.setFavourite(memory.id, next);
    if (isClosed) return;
    switch (result) {
      case ApiSuccess():
        emit(MemoryDetailsLoaded(memory.copyWith(isFavourite: next)));
      case ApiFailure(:final error):
        emit(MemoryDetailsLoaded(
          memory,
          message: error.isNotImplemented ? 'Favourites are coming soon.' : error.message,
        ));
    }
  }

  /// Returns true when the memory was deleted.
  Future<void> delete() async {
    final current = state;
    if (current is! MemoryDetailsLoaded || current.busy) return;
    emit(MemoryDetailsLoaded(current.memory, busy: true));
    final result = await _memories.delete(current.memory.id);
    if (isClosed) return;
    switch (result) {
      // 404: it is already gone (deleted on another screen or device).
      case ApiSuccess():
      case ApiFailure(error: ApiError(type: ApiErrorType.notFound)):
        emit(const MemoryDetailsDeleted());
      case ApiFailure(:final error):
        emit(MemoryDetailsLoaded(current.memory, message: error.message));
    }
  }
}
