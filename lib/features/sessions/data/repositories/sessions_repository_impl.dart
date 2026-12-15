import '../../../../core/networking/api_error.dart';
import '../../../../core/networking/api_result.dart';
import '../../../../core/networking/jwt.dart';
import '../../../../core/networking/safe_api_call.dart';
import '../../../../core/storage/token_storage.dart';
import '../../domain/entities/device_session.dart';
import '../../domain/repositories/sessions_repository.dart';
import '../data_sources/sessions_remote_data_source.dart';

class SessionsRepositoryImpl implements SessionsRepository {
  SessionsRepositoryImpl(this._remote, this._tokens);

  final SessionsRemoteDataSource _remote;
  final TokenStorage _tokens;

  @override
  Future<ApiResult<List<DeviceSession>>> getSessions() async {
    final result = await safeApiCall(() async => [for (final dto in await _remote.list()) dto.toEntity()]);
    List<DeviceSession> sessions;
    switch (result) {
      case ApiFailure():
        return result;
      case ApiSuccess(:final data):
        sessions = data;
    }

    // If the backend doesn't say which one is this device, the access token
    // does: it carries the session id as `sid`.
    if (!sessions.any((s) => s.isCurrent)) {
      final sid = readJwtClaim(await _tokens.readAccessToken(), 'sid');
      if (sid != null) {
        sessions = [for (final s in sessions) s.id == sid ? s.copyWith(isCurrent: true) : s];
      }
    }

    sessions.sort((a, b) {
      if (a.isCurrent != b.isCurrent) return a.isCurrent ? -1 : 1;
      final at = a.lastSeen, bt = b.lastSeen;
      if (at == null || bt == null) return at == null ? 1 : -1;
      return bt.compareTo(at);
    });
    return ApiSuccess(sessions);
  }

  @override
  Future<ApiResult<bool>> signOut(String sessionId) async {
    final result = await safeApiCall(() async {
      await _remote.revoke(sessionId);
      return true;
    });
    if (result case ApiFailure(:final error) when error.type == ApiErrorType.notFound && error.statusCode == 404) {
      return const ApiSuccess(true);
    }
    return result;
  }
}
