/// Keys for secure storage (tokens, cached user, PIN) and shared preferences.
abstract final class StorageKeys {
  // Secure storage.
  static const String accessToken = 'auth.access_token';
  static const String refreshToken = 'auth.refresh_token';
  static const String cachedUser = 'auth.cached_user';
  static const String appLockPinHash = 'security.app_lock_pin_hash';

  // Shared preferences.
  static const String onboardingSeen = 'app.onboarding_seen';
  static const String themeMode = 'app.theme_mode';
  static const String appLockEnabled = 'security.app_lock_enabled';
  static const String biometricUnlockEnabled = 'security.biometric_unlock_enabled';
  static const String defaultMemoryVisibility = 'privacy.default_memory_visibility';
  static const String memoryDrafts = 'memories.drafts';
}
