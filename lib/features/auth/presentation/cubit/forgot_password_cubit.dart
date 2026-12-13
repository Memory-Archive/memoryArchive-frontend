import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/networking/api_error.dart';
import '../../../../core/networking/api_result.dart';
import '../../domain/repositories/auth_repository.dart';

enum ForgotPasswordStatus {
  idle,
  submitting,

  /// The backend accepted the request ("check your inbox"). It answers the
  /// same whether or not the email has an account.
  sent,

  /// The backend answered 501: password reset isn't built on this server.
  unavailable,
  failure,
}

class ForgotPasswordState {
  const ForgotPasswordState({
    this.status = ForgotPasswordStatus.idle,
    this.error,
    this.sentCount = 0,
  });

  final ForgotPasswordStatus status;
  final ApiError? error;

  /// How many times a link was requested from this screen. Once it's above
  /// zero the screen keeps showing "Check your inbox", also while sending
  /// again or when sending again fails.
  final int sentCount;

  bool get isSubmitting => status == ForgotPasswordStatus.submitting;
  bool get hasSent => sentCount > 0;

  String? fieldError(String field) => error?.messageFor(field);

  /// General message above the button, when the error isn't about one field.
  String? get bannerMessage {
    final current = error;
    if (status != ForgotPasswordStatus.failure || current == null) return null;
    return current.fieldErrors.isEmpty ? current.message : null;
  }
}

class ForgotPasswordCubit extends Cubit<ForgotPasswordState> {
  ForgotPasswordCubit(this._repository) : super(const ForgotPasswordState());

  final AuthRepository _repository;

  /// The email of the last request, for "Send again". Kept in memory only.
  String? _email;

  Future<void> submit(String email) async {
    if (state.isSubmitting) return;
    _email = email;
    final sentCount = state.sentCount;
    emit(ForgotPasswordState(status: ForgotPasswordStatus.submitting, sentCount: sentCount));
    final result = await _repository.forgotPassword(email);
    if (isClosed) return;
    switch (result) {
      case ApiSuccess():
        emit(ForgotPasswordState(status: ForgotPasswordStatus.sent, sentCount: sentCount + 1));
      case ApiFailure(:final error) when error.isNotImplemented:
        emit(const ForgotPasswordState(status: ForgotPasswordStatus.unavailable));
      case ApiFailure(:final error):
        emit(ForgotPasswordState(
          status: ForgotPasswordStatus.failure,
          error: error,
          sentCount: sentCount,
        ));
    }
  }

  /// "Send again" on the "Check your inbox" state: same email as before.
  Future<void> resend() async {
    final email = _email;
    if (email != null) await submit(email);
  }

  /// Hides the server error once the user edits the email again.
  void clearError() {
    if (state.error != null) emit(ForgotPasswordState(sentCount: state.sentCount));
  }

  /// Back to an empty form, to use a different email.
  void reset() {
    _email = null;
    emit(const ForgotPasswordState());
  }
}
