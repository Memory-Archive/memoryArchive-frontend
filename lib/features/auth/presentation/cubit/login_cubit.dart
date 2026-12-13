import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/helpers/form_status.dart';
import '../../../../core/networking/api_error.dart';
import '../../../../core/networking/api_result.dart';
import '../../domain/repositories/auth_repository.dart';

class LoginState {
  const LoginState({this.status = FormStatus.idle, this.error, this.blockedUntil});

  final FormStatus status;
  final ApiError? error;

  /// Set after a 429 ("too many tries"): the button stays off until then.
  final DateTime? blockedUntil;

  bool get isBlocked => blockedUntil != null && blockedUntil!.isAfter(DateTime.now());

  bool get isSubmitting => status == FormStatus.submitting;

  String? fieldError(String field) => error?.messageFor(field);

  /// General message above the button, when the error isn't about one field.
  String? get bannerMessage {
    final current = error;
    if (status != FormStatus.failure || current == null) return null;
    // A 429 has its own note with a countdown.
    if (blockedUntil != null) return null;
    return current.fieldErrors.isEmpty ? current.message : null;
  }
}

class LoginCubit extends Cubit<LoginState> {
  LoginCubit(this._repository) : super(const LoginState());

  final AuthRepository _repository;

  /// On success the repository marks the session as logged in and the router
  /// opens Home by itself.
  Future<void> submit({required String email, required String password}) async {
    if (state.isSubmitting || state.isBlocked) return;
    emit(const LoginState(status: FormStatus.submitting));
    final result = await _repository.login(email: email, password: password);
    if (isClosed) return;
    switch (result) {
      case ApiSuccess():
        emit(const LoginState(status: FormStatus.success));
      case ApiFailure(:final error):
        emit(LoginState(
          status: FormStatus.failure,
          error: error,
          // No Retry-After from the server: wait a minute.
          blockedUntil: error.isRateLimited ? DateTime.now().add(error.retryAfter ?? const Duration(minutes: 1)) : null,
        ));
    }
  }

  /// Hides the server error once the user edits the form again.
  void clearError() {
    // Typing doesn't hide the "too many tries" countdown.
    if (state.error != null && !state.isBlocked) emit(const LoginState());
  }

  /// The countdown reached zero: the user may try again.
  void unblock() {
    if (state.blockedUntil != null) emit(const LoginState());
  }
}
