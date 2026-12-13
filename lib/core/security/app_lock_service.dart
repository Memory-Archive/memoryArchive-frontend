import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/storage_keys.dart';
import 'biometric_auth.dart';

/// App lock: a 4-digit PIN asked when the app opens or comes back after
/// being in the background. Fingerprint / face unlock can be turned on on
/// top of it; the PIN is always the fallback.
///
/// Only this device knows about it. The PIN is never sent to the server; a
/// salted SHA-256 hash of it is kept in secure storage, and the on/off switch
/// in shared preferences. The router listens to this service and shows the
/// lock screen while [isLocked] is true.
class AppLockService extends ChangeNotifier {
  AppLockService(this._prefs, this._secure, {BiometricAuth? biometrics})
      : _biometrics = biometrics ?? LocalBiometricAuth(),
        _enabled = _prefs.getBool(StorageKeys.appLockEnabled) ?? false,
        _biometricOn = _prefs.getBool(StorageKeys.biometricUnlockEnabled) ?? false {
    // Start locked, so the PIN is asked on every cold start.
    _locked = _enabled;
  }

  final SharedPreferences _prefs;
  final FlutterSecureStorage _secure;
  final BiometricAuth _biometrics;

  static const int pinLength = 4;

  /// How long the app may stay in the background before it locks again.
  static const Duration relockAfter = Duration(seconds: 30);

  bool _enabled;
  bool _biometricOn;
  bool _locked = false;
  DateTime? _pausedAt;

  /// True while the system fingerprint / face prompt is open. The prompt can
  /// pause the app on some phones; that must not count as "went away".
  bool _authenticating = false;

  /// The automatic prompt is shown once each time the app locks. After a
  /// cancel or failure the PIN pad stays, and the user can tap the
  /// fingerprint button to try again.
  bool _autoPromptUsed = false;

  bool get isEnabled => _enabled;
  bool get isLocked => _enabled && _locked;

  /// Fingerprint / face unlock is on (only possible while the PIN lock is).
  bool get isBiometricEnabled => _enabled && _biometricOn;
  bool get isAuthenticating => _authenticating;

  Future<BiometricSupport> biometricSupport() => _biometrics.support();

  /// Turns fingerprint / face unlock on or off (Settings → App lock).
  ///
  /// Turning it on asks for a fingerprint / face once, so it's only saved
  /// if it really works on this phone. Returns the new state.
  Future<bool> setBiometricEnabled(bool on) async {
    if (on) {
      if (!_enabled) return false;
      if (await _biometrics.support() != BiometricSupport.available) return false;
      final ok = await _runPrompt('Confirm it\'s you to turn on fingerprint / face unlock');
      if (!ok) return false;
    }
    _biometricOn = on;
    await _prefs.setBool(StorageKeys.biometricUnlockEnabled, on);
    notifyListeners();
    return on;
  }

  /// Shows the fingerprint / face prompt and unlocks if it succeeds.
  /// False means "show the PIN pad" (cancelled, failed, not set up).
  Future<bool> unlockWithBiometrics() async {
    if (!isLocked || !isBiometricEnabled || _authenticating) return false;
    final ok = await _runPrompt('Unlock Dawenha');
    if (ok && _locked) {
      _locked = false;
      notifyListeners();
    }
    return ok;
  }

  /// The lock screen calls this when it appears: the prompt opens by itself
  /// once per lock, not again after a cancel.
  Future<bool> autoUnlockWithBiometrics() async {
    if (_autoPromptUsed || !isLocked || !isBiometricEnabled) return false;
    _autoPromptUsed = true;
    return unlockWithBiometrics();
  }

  Future<bool> _runPrompt(String reason) async {
    _authenticating = true;
    try {
      return await _biometrics.authenticate(reason);
    } finally {
      _authenticating = false;
      _pausedAt = null; // the prompt itself doesn't count as time away
    }
  }

  /// Turns the lock on with a new PIN (also used for "Change PIN").
  Future<void> setPin(String pin) async {
    await _secure.write(key: StorageKeys.appLockPinHash, value: _hash(pin));
    _enabled = true;
    _locked = false;
    await _prefs.setBool(StorageKeys.appLockEnabled, true);
    notifyListeners();
  }

  Future<bool> verify(String pin) async {
    String? saved;
    try {
      saved = await _secure.read(key: StorageKeys.appLockPinHash);
    } catch (_) {
      saved = null;
    }
    final ok = saved != null && saved == _hash(pin);
    if (ok) {
      _locked = false;
      notifyListeners();
    }
    return ok;
  }

  /// Turns the lock off and forgets the PIN. Also used by "Forgot PIN?" and
  /// Log out. Fingerprint / face unlock goes off with it.
  Future<void> disable() async {
    _enabled = false;
    _locked = false;
    _biometricOn = false;
    await _prefs.setBool(StorageKeys.appLockEnabled, false);
    await _prefs.setBool(StorageKeys.biometricUnlockEnabled, false);
    try {
      await _secure.delete(key: StorageKeys.appLockPinHash);
    } catch (_) {}
    notifyListeners();
  }

  /// Called from `app.dart` when the app goes to the background.
  void onPaused() {
    if (_authenticating) return;
    _pausedAt ??= DateTime.now();
  }

  /// Called from `app.dart` when the app comes back.
  void onResumed() {
    final pausedAt = _pausedAt;
    _pausedAt = null;
    if (!_enabled || pausedAt == null) return;
    if (DateTime.now().difference(pausedAt) >= relockAfter) {
      _locked = true;
      _autoPromptUsed = false; // a new lock: prompt again
      notifyListeners();
    }
  }

  // The salt keeps the same PIN from giving the same hash on every phone.
  // It doesn't make a 4-digit PIN strong; the secure storage does the real
  // protection.
  static String _hash(String pin) =>
      sha256.convert(utf8.encode('dawenha.app-lock.v1:$pin')).toString();
}
