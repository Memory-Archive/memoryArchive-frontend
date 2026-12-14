import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/networking/api_error.dart';
import '../../../../core/networking/api_result.dart';
import '../../domain/entities/device_session.dart';
import '../../domain/repositories/sessions_repository.dart';

enum SessionsStatus { loading, ready, comingSoon, failure }

class SessionsState {
  const SessionsState({
    this.status = SessionsStatus.loading,
    this.sessions = const [],
    this.error,
    this.busyIds = const {},
    this.signingOutOthers = false,
    this.message,
    this.messageId = 0,
  });

  final SessionsStatus status;
  final List<DeviceSession> sessions;
  final ApiError? error;

  /// Sessions being signed out right now (their button shows a spinner).
  final Set<String> busyIds;
  final bool signingOutOthers;

  /// One-off toast. [messageId] changes every time, so the same text twice
  /// still shows twice.
  final String? message;
  final int messageId;

  List<DeviceSession> get others => [for (final s in sessions) if (!s.isCurrent) s];

  /// "Sign out all other devices" is only safe when we know which session is
  /// this one; otherwise it could sign this phone out too.
  bool get knowsCurrent => sessions.any((s) => s.isCurrent);
  bool get canSignOutOthers => knowsCurrent && others.isNotEmpty && !signingOutOthers;

  SessionsState copyWith({
    SessionsStatus? status,
    List<DeviceSession>? sessions,
    ApiError? error,
    Set<String>? busyIds,
    bool? signingOutOthers,
    String? message,
  }) =>
      SessionsState(
        status: status ?? this.status,
        sessions: sessions ?? this.sessions,
        error: error,
        busyIds: busyIds ?? this.busyIds,
        signingOutOthers: signingOutOthers ?? this.signingOutOthers,
        message: message,
        messageId: message == null ? messageId : messageId + 1,
      );
}

/// Settings → Devices: the user's active sessions, sign out one, or sign out
/// every other device. This device can't be signed out here (that's Log out).
class SessionsCubit extends Cubit<SessionsState> {
  SessionsCubit(this._repository) : super(const SessionsState());

  final SessionsRepository _repository;

  static const String comingSoonMessage = 'Seeing and signing out your devices is coming soon.';

  Future<void> load() async {
    if (state.sessions.isEmpty && state.status != SessionsStatus.loading) {
      emit(state.copyWith(status: SessionsStatus.loading));
    }
    final result = await _repository.getSessions();
    if (isClosed) return;
    emit(switch (result) {
      ApiSuccess(:final data) => state.copyWith(status: SessionsStatus.ready, sessions: data),
      ApiFailure(:final error) when error.isNotImplemented => state.copyWith(status: SessionsStatus.comingSoon, error: error),
      // A refresh that fails keeps the list that's already showing.
      ApiFailure(:final error) when state.sessions.isNotEmpty =>
        state.copyWith(status: SessionsStatus.ready, message: error.message),
      ApiFailure(:final error) => state.copyWith(status: SessionsStatus.failure, error: error),
    });
  }

  Future<void> signOut(DeviceSession session) async {
    if (session.isCurrent || state.busyIds.contains(session.id) || state.signingOutOthers) return;
    emit(state.copyWith(busyIds: {...state.busyIds, session.id}));
    final result = await _repository.signOut(session.id);
    if (isClosed) return;
    final busy = {...state.busyIds}..remove(session.id);
    emit(switch (result) {
      ApiSuccess() => state.copyWith(
          busyIds: busy,
          sessions: [for (final s in state.sessions) if (s.id != session.id) s],
          message: 'Signed out of ${session.displayName}.',
        ),
      ApiFailure(:final error) => state.copyWith(
          busyIds: busy,
          message: error.isNotImplemented ? comingSoonMessage : error.message,
        ),
    });
  }

  /// Signs out every session except this one, one by one, and says how it
  /// went. Sessions that fail stay in the list so the user can try again.
  Future<void> signOutOthers() async {
    if (!state.canSignOutOthers) return;
    final targets = state.others;
    emit(state.copyWith(signingOutOthers: true, busyIds: {for (final s in targets) s.id}));

    final signedOut = <String>{};
    ApiError? lastError;
    for (final session in targets) {
      final result = await _repository.signOut(session.id);
      if (isClosed) return;
      switch (result) {
        case ApiSuccess():
          signedOut.add(session.id);
        case ApiFailure(:final error):
          lastError = error;
      }
      // 501: the route isn't built yet, so the rest would fail too.
      if (lastError?.isNotImplemented ?? false) break;
    }

    final failed = targets.length - signedOut.length;
    final String message;
    if (lastError?.isNotImplemented ?? false) {
      message = comingSoonMessage;
    } else if (failed == 0) {
      message = signedOut.length == 1 ? 'Signed out of 1 other device.' : 'Signed out of ${signedOut.length} other devices.';
    } else if (signedOut.isEmpty) {
      message = "Couldn't sign out your other devices. ${lastError?.message ?? ''}".trim();
    } else {
      message = "Signed out of ${signedOut.length}, but $failed couldn't be signed out. Try again.";
    }

    emit(state.copyWith(
      signingOutOthers: false,
      busyIds: const {},
      sessions: [for (final s in state.sessions) if (!signedOut.contains(s.id)) s],
      message: message,
    ));
  }
}
