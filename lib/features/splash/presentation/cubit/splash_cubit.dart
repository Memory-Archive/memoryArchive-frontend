import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../auth/domain/repositories/auth_repository.dart';

/// Shows the splash for a moment, then restores the saved session.
///
/// When the check finishes, [SessionManager] changes. Logged in: the router
/// moves on to Home by itself. Logged out: the splash stays and shows its
/// "Begin" and "I already have a sky" buttons.
class SplashCubit extends Cubit<bool> {
  SplashCubit(this._authRepository) : super(false);

  final AuthRepository _authRepository;

  /// The splash stays at least this long, so the stars can form the word.
  static const Duration minimumDisplay = Duration(milliseconds: 2600);

  Future<void> start() async {
    // Wait first: restoreSession() updates the session as soon as it's done,
    // and the router leaves the splash at that moment.
    await Future<void>.delayed(minimumDisplay);
    await _authRepository.restoreSession();
    if (!isClosed) emit(true);
  }
}
