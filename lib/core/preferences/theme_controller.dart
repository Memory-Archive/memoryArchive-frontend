import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/storage_keys.dart';

/// Light / dark / system, chosen in Settings → Appearance and saved on the
/// device. `app.dart` listens to it and rebuilds the theme.
///
/// The app starts in **dark** mode, the design's Night sky. Light mode is
/// the Day sky, used when the user picks it (or System on a light phone).
class ThemeController extends ValueNotifier<ThemeMode> {
  ThemeController(this._prefs) : super(_read(_prefs));

  final SharedPreferences _prefs;

  static ThemeMode _read(SharedPreferences prefs) =>
      switch (prefs.getString(StorageKeys.themeMode)) {
        'light' => ThemeMode.light,
        'system' => ThemeMode.system,
        _ => ThemeMode.dark,
      };

  Future<void> setMode(ThemeMode mode) async {
    value = mode;
    await _prefs.setString(StorageKeys.themeMode, mode.name);
  }
}