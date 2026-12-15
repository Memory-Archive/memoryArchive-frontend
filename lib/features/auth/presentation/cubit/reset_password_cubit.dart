import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/networking/api_error.dart';
import '../../../../core/networking/api_result.dart';
import '../../domain/repositories/auth_repository.dart';

enum ResetPasswordStatus {
  idle,
  submitting,

  /// The password was changed. The user logs in with it next.
  success,

  /// The link can't be used: expired (links last 30 minutes), already used,
  /// replaced by a newer link, unknown, or missing. The backend gives one
  /// message for all of these.
  invalidLink,

  /// The backend answered 501: password reset isn't built on this server.
  unavailable,
  failure,
}

class ResetPasswordState {
  const ResetPasswordState({this.status = ResetPasswordStatus.idle, this.error});

  final ResetPasswordStatus status;
  final ApiError? error;

  bool get isSubmitting => status == ResetPasswordStatus.submitting;

  String? fieldError(String field) => error?.messageFor(field);

  /// General message above the button, when the error isn't about one field.
  String? get bannerMessage {
    final current = error;
    if (status != ResetPasswordStatus.failure || current == null) return null;
    return current.fieldErrors.isEmpty ? current.message : null;
  }
}

class ResetPasswordCubit extends Cubit<ResetPasswordState> {
  ResetPasswordCubit(this._repository) : super(const ResetPasswordState());

  final AuthRepository _repository;

  Future<void> submit({required String token, required String password}) async {
    if (state.isSubmitting) return;
    if (token.trim().isEmpty) {
      emit(const ResetPasswordState(status: ResetPasswordStatus.invalidLink));
      return;
    }
    emit(const ResetPasswordState(status: ResetPasswordStatus.submitting));
    final result = await _repository.resetPassword(token: token, password: password);
    if (isClosed) return;
    switch (result) {
      case ApiSuccess():
        emit(const ResetPasswordState(status: ResetPasswordStatus.success));
      case ApiFailure(:final error) when error.isNotImplemented:
        emit(ResetPasswordState(status: ResetPasswordStatus.unavailable, error: error));
      case ApiFailure(:final error) when error.messageFor('token') != null:
        emit(ResetPasswordState(status: ResetPasswordStatus.invalidLink, error: error));
      case ApiFailure(:final error):
        emit(ResetPasswordState(status: ResetPasswordStatus.failure, error: error));
    }
  }

  /// Hides the server error once the user edits the form again.
  void clearError() {
    if (state.status == ResetPasswordStatus.failure) emit(const ResetPasswordState());
  }
}
