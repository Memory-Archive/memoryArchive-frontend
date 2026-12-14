/// One place where the user is logged in (a row in `auth_sessions`).
class DeviceSession {
  const DeviceSession({
    required this.id,
    this.deviceName,
    this.userAgent,
    this.ipAddress,
    this.createdAt,
    this.lastActiveAt,
    this.isCurrent = false,
  });

  final String id;
  final String? deviceName;
  final String? userAgent;
  final String? ipAddress;

  /// When this session started (log in, or the last token refresh: the
  /// backend starts a new session row on every refresh).
  final DateTime? createdAt;

  /// The backend's last-active time if it sends one, else [createdAt].
  final DateTime? lastActiveAt;

  /// This phone / browser.
  final bool isCurrent;

  DateTime? get lastSeen => lastActiveAt ?? createdAt;

  /// A name a person recognises: the saved device name, or a guess from the
  /// browser's user agent.
  String get displayName {
    final name = deviceName?.trim();
    if (name != null && name.isNotEmpty) return name;
    final ua = (userAgent ?? '').toLowerCase();
    final os = ua.contains('android')
        ? 'Android'
        : (ua.contains('iphone') || ua.contains('ipad'))
            ? 'iPhone / iPad'
            : ua.contains('windows')
                ? 'Windows'
                : ua.contains('mac os')
                    ? 'Mac'
                    : ua.contains('linux')
                        ? 'Linux'
                        : null;
    final browser = ua.contains('edg/')
        ? 'Edge'
        : ua.contains('chrome/')
            ? 'Chrome'
            : ua.contains('firefox/')
                ? 'Firefox'
                : ua.contains('safari/')
                    ? 'Safari'
                    : ua.contains('dart/')
                        ? 'Dawenha app'
                        : null;
    if (browser != null && os != null) return '$browser on $os';
    return browser ?? os ?? 'Unknown device';
  }

  DeviceKind get kind {
    final text = '${deviceName ?? ''} ${userAgent ?? ''}'.toLowerCase();
    if (text.contains('web') || text.contains('chrome') || text.contains('firefox') || text.contains('safari')) {
      return DeviceKind.browser;
    }
    if (text.contains('android') || text.contains('ios') || text.contains('iphone') || text.contains('dart/')) {
      return DeviceKind.phone;
    }
    if (text.contains('windows') || text.contains('mac') || text.contains('linux')) return DeviceKind.computer;
    return DeviceKind.unknown;
  }

  DeviceSession copyWith({bool? isCurrent}) => DeviceSession(
        id: id,
        deviceName: deviceName,
        userAgent: userAgent,
        ipAddress: ipAddress,
        createdAt: createdAt,
        lastActiveAt: lastActiveAt,
        isCurrent: isCurrent ?? this.isCurrent,
      );
}

enum DeviceKind { phone, browser, computer, unknown }
