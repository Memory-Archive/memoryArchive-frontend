import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';

/// What this phone can do for fingerprint / face unlock.
enum BiometricSupport {
  /// Has the hardware and at least one fingerprint or face is set up.
  available,

  /// Has the hardware, but nothing is set up in the phone's settings.
  notEnrolled,

  /// No hardware, or not supported here (web, desktop, tests).
  unsupported,
}

/// Thin wrapper around `local_auth`, so [AppLockService] can be tested with a
/// fake and the plugin is only touched in one place.
abstract interface class BiometricAuth {
  Future<BiometricSupport> support();

  /// Shows the system fingerprint / face prompt. True only if the user was
  /// recognised; false if they cancelled, failed, or anything went wrong.
  Future<bool> authenticate(String reason);
}

class LocalBiometricAuth implements BiometricAuth {
  LocalBiometricAuth([LocalAuthentication? auth]) : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  @override
  Future<BiometricSupport> support() async {
    if (kIsWeb) return BiometricSupport.unsupported;
    try {
      final hardware = await _auth.canCheckBiometrics;
      final device = await _auth.isDeviceSupported();
      if (!hardware || !device) return BiometricSupport.unsupported;
      // canCheckBiometrics only says the hardware exists; the list says what
      // the user has actually set up.
      final enrolled = await _auth.getAvailableBiometrics();
      return enrolled.isEmpty ? BiometricSupport.notEnrolled : BiometricSupport.available;
    } catch (exception) {
      // MissingPluginException (web, tests) or a platform error.
      if (kDebugMode) debugPrint('Biometric support check failed: $exception');
      return BiometricSupport.unsupported;
    }
  }

  @override
  Future<bool> authenticate(String reason) async {
    if (kIsWeb) return false;
    try {
      // biometricOnly: the PIN pad is our fallback, not the phone's own
      // passcode screen.
      return await _auth.authenticate(localizedReason: reason, biometricOnly: true);
    } catch (exception) {
      // Lockout after too many tries, nothing enrolled, user cancelled on
      // some devices... all of them mean "use the PIN".
      if (kDebugMode) debugPrint('Biometric unlock failed: $exception');
      return false;
    }
  }
}
