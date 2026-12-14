import '../../../../core/networking/json_helpers.dart';
import '../../domain/entities/device_session.dart';

/// One session from `GET /users/me/sessions`. Accepts camelCase and
/// snake_case, and `isCurrent` / `current` if the backend marks this device.
class SessionDto {
  const SessionDto({
    required this.id,
    this.deviceName,
    this.userAgent,
    this.ipAddress,
    this.createdAt,
    this.lastActiveAt,
    this.isCurrent,
  });

  factory SessionDto.fromJson(Map<String, dynamic> json) {
    final current = json['isCurrent'] ?? json['is_current'] ?? json['current'];
    return SessionDto(
      id: readRequiredString(json, const ['id', 'sessionId', 'session_id'], 'SessionDto'),
      deviceName: readString(json, const ['deviceName', 'device_name']),
      userAgent: readString(json, const ['userAgent', 'user_agent']),
      ipAddress: readString(json, const ['ipAddress', 'ip_address', 'ip']),
      createdAt: readDate(json, const ['createdAt', 'created_at']),
      lastActiveAt: readDate(json, const ['lastActiveAt', 'last_active_at', 'lastUsedAt', 'last_used_at']),
      isCurrent: current is bool ? current : null,
    );
  }

  final String id;
  final String? deviceName;
  final String? userAgent;
  final String? ipAddress;
  final DateTime? createdAt;
  final DateTime? lastActiveAt;
  final bool? isCurrent;

  DeviceSession toEntity() => DeviceSession(
        id: id,
        deviceName: deviceName,
        userAgent: userAgent,
        ipAddress: ipAddress,
        createdAt: createdAt,
        lastActiveAt: lastActiveAt,
        isCurrent: isCurrent ?? false,
      );
}

/// The list may come as `data: [...]`, `data: { sessions: [...] }` or
/// `data: { items: [...] }`.
List<SessionDto> parseSessions(Object? body) {
  final data = unwrapData(body);
  Object? list = data;
  if (data is Map) list = data['sessions'] ?? data['items'];
  return [
    for (final item in asJsonList(list, 'sessions')) SessionDto.fromJson(asJsonMap(item, 'session')),
  ];
}
