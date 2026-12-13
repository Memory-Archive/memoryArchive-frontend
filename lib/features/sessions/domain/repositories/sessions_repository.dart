import '../../../../core/networking/api_result.dart';
import '../entities/device_session.dart';

abstract interface class SessionsRepository {
  /// Active sessions, this device first, then the most recently active.
  /// This device is marked with `isCurrent`.
  Future<ApiResult<List<DeviceSession>>> getSessions();

  /// Signs one session out. A 404 counts as done (it already ended).
  Future<ApiResult<bool>> signOut(String sessionId);
}
