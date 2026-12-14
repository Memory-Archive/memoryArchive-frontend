import 'package:dio/dio.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/networking/mock_http_error.dart';
import '../models/session_dto.dart';

/// `/users/me/sessions` (DAW-36). Both routes answer 501 on `main` for now;
/// the app shows "coming soon" until they're built.
abstract interface class SessionsRemoteDataSource {
  /// `GET /users/me/sessions`: active (not revoked, not expired) sessions.
  Future<List<SessionDto>> list();

  /// `DELETE /users/me/sessions/:id`: signs that session out.
  Future<void> revoke(String id);
}

class SessionsRemoteDataSourceImpl implements SessionsRemoteDataSource {
  SessionsRemoteDataSourceImpl(this._dio);

  final Dio _dio;

  @override
  Future<List<SessionDto>> list() async {
    final response = await _dio.get<dynamic>(ApiEndpoints.mySessions);
    return parseSessions(response.data);
  }

  @override
  Future<void> revoke(String id) => _dio.delete<dynamic>(ApiEndpoints.mySession(id));
}

/// For `USE_MOCK=true`: this phone plus two others. A device whose name
/// contains "stuck" refuses to sign out, to show the error state.
class MockSessionsRemoteDataSource implements SessionsRemoteDataSource {
  final List<SessionDto> _sessions = [
    SessionDto(
      id: 'mock-current',
      deviceName: 'Dawenha app (android)',
      ipAddress: '197.34.10.2',
      createdAt: DateTime.now().subtract(const Duration(minutes: 3)),
      isCurrent: true,
    ),
    SessionDto(
      id: 'mock-laptop',
      userAgent: 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0 Safari/537.36',
      deviceName: 'Dawenha app (web)',
      ipAddress: '41.65.3.77',
      createdAt: DateTime.now().subtract(const Duration(hours: 5)),
    ),
    SessionDto(
      id: 'mock-iphone',
      deviceName: 'Dawenha app (iOS)',
      ipAddress: '156.204.8.19',
      createdAt: DateTime.now().subtract(const Duration(days: 4)),
    ),
  ];

  @override
  Future<List<SessionDto>> list() async {
    await mockDelay(400);
    return List.of(_sessions);
  }

  @override
  Future<void> revoke(String id) async {
    await mockDelay(500);
    final index = _sessions.indexWhere((s) => s.id == id);
    if (index < 0) throw mockHttpError(ApiEndpoints.mySession(id), 404, {'message': 'Session not found'});
    if ((_sessions[index].deviceName ?? '').toLowerCase().contains('stuck')) {
      throw mockHttpError(ApiEndpoints.mySession(id), 500, {'message': 'boom'});
    }
    _sessions.removeAt(index);
  }
}
