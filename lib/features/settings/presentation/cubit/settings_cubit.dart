import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/security/app_lock_service.dart';
import '../../../auth/domain/repositories/auth_repository.dart';

/// `true` while logging out.
class SettingsCubit extends Cubit<bool> {
  SettingsCubit(this._authRepository, this._appLock) : super(false);

  final AuthRepository _authRepository;
  final AppLockService _appLock;

  /// Calls `POST /auth/logout` and clears the device (tokens, cached user and
  /// the app lock PIN). The router then opens the log-in screen by itself.
  Future<void> logout() async {
    if (state) return;
    emit(true);
    await _appLock.disable();
    await _authRepository.logout();
    if (!isClosed) emit(false);
  }
}
