import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/storage_keys.dart';

/// App lock: a 4-digit PIN asked when the app opens or comes back after
/// being in the background.
///
/// Only this device knows about it. The PIN is never sent to the server; a
/// salted SHA-256 hash of it is kept in secure storage, and the on/off switch
/// in shared preferences. The router listens to this service and shows the
/// lock screen while [isLocked] is true.
class AppLockService extends ChangeNotifier {
  AppLockService(this._prefs, this._secure)
      : _enabled = _prefs.getBool(StorageKeys.appLockEnabled) ?? false {
    // Start locked, so the PIN is asked on every cold start.
    _locked = _enabled;
  }

  final SharedPreferences _prefs;
  final FlutterSecureStorage _secure;

  static const int pinLength = 4;

  /// How long the app may stay in the background before it locks again.
  static const Duration relockAfter = Duration(seconds: 30);

  bool _enabled;
  bool _locked = false;
  DateTime? _pausedAt;

  bool get isEnabled => _enabled;
  bool get isLocked => _enabled && _locked;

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

  /// Turns the lock off and forgets the PIN. Also used by "Forgot PIN?",
  /// which logs the user out.
  Future<void> disable() async {
    _enabled = false;
    _locked = false;
    await _prefs.setBool(StorageKeys.appLockEnabled, false);
    try {
      await _secure.delete(key: StorageKeys.appLockPinHash);
    } catch (_) {}
    notifyListeners();
  }

  /// Called from `app.dart` when the app goes to the background.
  void onPaused() => _pausedAt = DateTime.now();

  /// Called from `app.dart` when the app comes back.
  void onResumed() {
    final pausedAt = _pausedAt;
    _pausedAt = null;
    if (!_enabled || pausedAt == null) return;
    if (DateTime.now().difference(pausedAt) >= relockAfter) {
      _locked = true;
      notifyListeners();
    }
  }

  // The salt keeps the same PIN from giving the same hash on every phone.
  // It doesn't make a 4-digit PIN strong; the secure storage does the real
  // protection.
  static String _hash(String pin) =>
      sha256.convert(utf8.encode('dawenha.app-lock.v1:$pin')).toString();
}
