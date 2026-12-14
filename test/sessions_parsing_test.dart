import 'dart:convert';

import 'package:dawenha/core/networking/api_result.dart';
import 'package:dawenha/core/networking/jwt.dart';
import 'package:dawenha/core/storage/token_storage.dart';
import 'package:dawenha/features/sessions/data/data_sources/sessions_remote_data_source.dart';
import 'package:dawenha/features/sessions/data/models/session_dto.dart';
import 'package:dawenha/features/sessions/data/repositories/sessions_repository_impl.dart';
import 'package:dawenha/features/sessions/domain/entities/device_session.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

String _jwt(Map<String, dynamic> payload) {
  String part(Object json) => base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');
  return '${part({'alg': 'HS256', 'typ': 'JWT'})}.${part(payload)}.signature';
}

class _ListOnly implements SessionsRemoteDataSource {
  _ListOnly(this.items);

  final List<SessionDto> items;

  @override
  Future<List<SessionDto>> list() async => items;

  @override
  Future<void> revoke(String id) async {}
}

void main() {
  group('parseSessions', () {
    test('reads data.sessions with snake_case keys', () {
      final sessions = parseSessions({
        'message': 'OK',
        'data': {
          'sessions': [
            {
              'id': 's1',
              'device_name': 'Dawenha app (android)',
              'ip_address': '10.0.0.1',
              'created_at': '2026-12-13T18:00:00.000Z',
              'is_current': true,
            },
          ],
        },
      });
      final s = sessions.single.toEntity();
      expect(s.id, 's1');
      expect(s.deviceName, 'Dawenha app (android)');
      expect(s.ipAddress, '10.0.0.1');
      expect(s.createdAt, isNotNull);
      expect(s.isCurrent, isTrue);
    });

    test('reads a plain list in data, or data.items', () {
      expect(parseSessions({'data': [{'id': 'a'}]}).single.id, 'a');
      expect(parseSessions({'data': {'items': [{'id': 'b'}]}}).single.id, 'b');
    });
  });

  test('readJwtClaim reads sid and survives junk', () {
    expect(readJwtClaim(_jwt({'sub': 'u1', 'sid': 'abc'}), 'sid'), 'abc');
    expect(readJwtClaim('not-a-jwt', 'sid'), isNull);
    expect(readJwtClaim(null, 'sid'), isNull);
  });

  test('displayName guesses from the user agent when there is no name', () {
    const chrome = DeviceSession(
      id: 'x',
      userAgent: 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0 Safari/537.36',
    );
    expect(chrome.displayName, 'Chrome on Windows');
    expect(const DeviceSession(id: 'y').displayName, 'Unknown device');
    expect(const DeviceSession(id: 'z', deviceName: 'Dawenha app (android)').kind, DeviceKind.phone);
  });

  test('the repository marks this device from the access token and puts it first', () async {
    FlutterSecureStorage.setMockInitialValues({'auth.access_token': _jwt({'sub': 'u1', 'sid': 's2'})});
    final repository = SessionsRepositoryImpl(
      _ListOnly([
        SessionDto(id: 's1', createdAt: DateTime(2026, 12, 13, 10)),
        SessionDto(id: 's2', createdAt: DateTime(2026, 12, 1)),
        SessionDto(id: 's3', createdAt: DateTime(2026, 12, 12)),
      ]),
      TokenStorage(const FlutterSecureStorage()),
    );
    final result = await repository.getSessions();
    final sessions = (result as ApiSuccess<List<DeviceSession>>).data;
    expect(sessions.map((s) => s.id), ['s2', 's1', 's3']);
    expect(sessions.first.isCurrent, isTrue);
  });
}
