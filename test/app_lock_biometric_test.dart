import 'package:dawenha/core/constants/storage_keys.dart';
import 'package:dawenha/core/security/app_lock_service.dart';
import 'package:dawenha/core/security/biometric_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeBiometrics implements BiometricAuth {
  BiometricSupport supportResult = BiometricSupport.available;
  bool authenticateResult = true;
  int prompts = 0;

  @override
  Future<BiometricSupport> support() async => supportResult;

  @override
  Future<bool> authenticate(String reason) async {
    prompts++;
    return authenticateResult;
  }
}

void main() {
  late _FakeBiometrics biometrics;

  setUp(() {
    biometrics = _FakeBiometrics();
    FlutterSecureStorage.setMockInitialValues({});
  });

  Future<(AppLockService, SharedPreferences)> service({bool lockOn = false, bool biometricOn = false}) async {
    SharedPreferences.setMockInitialValues({
      StorageKeys.appLockEnabled: lockOn,
      StorageKeys.biometricUnlockEnabled: biometricOn,
    });
    final prefs = await SharedPreferences.getInstance();
    return (AppLockService(prefs, const FlutterSecureStorage(), biometrics: biometrics), prefs);
  }

  test('off by default, and can\'t be turned on without the PIN lock', () async {
    final (lock, _) = await service();
    expect(lock.isBiometricEnabled, isFalse);
    expect(await lock.setBiometricEnabled(true), isFalse);
    expect(biometrics.prompts, 0);
  });

  test('turning it on asks once and is saved', () async {
    final (lock, prefs) = await service();
    await lock.setPin('1234');
    expect(await lock.setBiometricEnabled(true), isTrue);
    expect(biometrics.prompts, 1);
    expect(lock.isBiometricEnabled, isTrue);
    expect(prefs.getBool(StorageKeys.biometricUnlockEnabled), isTrue);
  });

  test('stays off if the confirm prompt is cancelled', () async {
    final (lock, _) = await service();
    await lock.setPin('1234');
    biometrics.authenticateResult = false;
    expect(await lock.setBiometricEnabled(true), isFalse);
    expect(lock.isBiometricEnabled, isFalse);
  });

  test('stays off when nothing is enrolled, without prompting', () async {
    final (lock, _) = await service();
    await lock.setPin('1234');
    biometrics.supportResult = BiometricSupport.notEnrolled;
    expect(await lock.setBiometricEnabled(true), isFalse);
    expect(biometrics.prompts, 0);
  });

  test('a cold start with it on is locked, and a fingerprint unlocks', () async {
    final (lock, _) = await service(lockOn: true, biometricOn: true);
    expect(lock.isLocked, isTrue);
    expect(await lock.autoUnlockWithBiometrics(), isTrue);
    expect(lock.isLocked, isFalse);
  });

  test('cancel leaves it locked and the automatic prompt is not repeated', () async {
    final (lock, _) = await service(lockOn: true, biometricOn: true);
    biometrics.authenticateResult = false;
    expect(await lock.autoUnlockWithBiometrics(), isFalse);
    expect(lock.isLocked, isTrue);
    expect(await lock.autoUnlockWithBiometrics(), isFalse);
    expect(biometrics.prompts, 1, reason: 'only one automatic prompt per lock');

    // The "Use fingerprint / face" button can still try again.
    biometrics.authenticateResult = true;
    expect(await lock.unlockWithBiometrics(), isTrue);
    expect(lock.isLocked, isFalse);
  });

  test('the PIN still unlocks with biometrics on', () async {
    final (lock, _) = await service();
    await lock.setPin('1234');
    await lock.setBiometricEnabled(true);
    final (again, _) = await service(lockOn: true, biometricOn: true);
    // Same secure storage mock, so the PIN hash is still there.
    expect(again.isLocked, isTrue);
    expect(await again.verify('1234'), isTrue);
    expect(again.isLocked, isFalse);
  });

  test('turning the app lock off (also Forgot PIN and Log out) turns biometrics off', () async {
    final (lock, prefs) = await service();
    await lock.setPin('1234');
    await lock.setBiometricEnabled(true);
    await lock.disable();
    expect(lock.isBiometricEnabled, isFalse);
    expect(prefs.getBool(StorageKeys.biometricUnlockEnabled), isFalse);

    // Turning the PIN lock on again doesn't bring biometrics back by itself.
    await lock.setPin('5678');
    expect(lock.isBiometricEnabled, isFalse);
  });
}
