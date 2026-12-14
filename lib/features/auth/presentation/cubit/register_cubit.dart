import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/helpers/form_status.dart';
import '../../../../core/networking/api_error.dart';
import '../../../../core/networking/api_result.dart';
import '../../domain/repositories/auth_repository.dart';

class RegisterState {
  const RegisterState({this.status = FormStatus.idle, this.error, this.blockedUntil});

  final FormStatus status;
  final ApiError? error;

  /// Set after a 429 ("too many tries"): the button stays off until then.
  final DateTime? blockedUntil;

  bool get isBlocked => blockedUntil != null && blockedUntil!.isAfter(DateTime.now());

  bool get isSubmitting => status == FormStatus.submitting;

  String? fieldError(String field) => error?.messageFor(field);

  String? get bannerMessage {
    final current = error;
    if (status != FormStatus.failure || current == null) return null;
    // A 429 has its own note with a countdown.
    if (blockedUntil != null) return null;
    return current.fieldErrors.isEmpty ? current.message : null;
  }
}

class RegisterCubit extends Cubit<RegisterState> {
  RegisterCubit(this._repository) : super(const RegisterState());

  final AuthRepository _repository;

  /// Signs up, then logs in. On success the router opens Home by itself.
  Future<void> submit({
    required String username,
    required String email,
    required String password,
  }) async {
    if (state.isSubmitting || state.isBlocked) return;
    emit(const RegisterState(status: FormStatus.submitting));
    final result = await _repository.register(
      username: username,
      email: email,
      password: password,
    );
    if (isClosed) return;
    switch (result) {
      case ApiSuccess():
        emit(const RegisterState(status: FormStatus.success));
      case ApiFailure(:final error):
        emit(RegisterState(
          status: FormStatus.failure,
          error: error,
          // No Retry-After from the server: wait a minute.
          blockedUntil: error.isRateLimited ? DateTime.now().add(error.retryAfter ?? const Duration(minutes: 1)) : null,
        ));
    }
  }

  void clearError() {
    // Typing doesn't hide the "too many tries" countdown.
    if (state.error != null && !state.isBlocked) emit(const RegisterState());
  }

  /// The countdown reached zero: the user may try again.
  void unblock() {
    if (state.blockedUntil != null) emit(const RegisterState());
  }
}
