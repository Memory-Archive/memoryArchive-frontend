import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/storage_keys.dart';

/// Light / dark / system, chosen in Settings → Appearance and saved on the
/// device. `app.dart` listens to it and rebuilds the theme.
///
/// The app starts in **light** mode. Dark mode is used only when the user
/// picks Dark (or System on a phone that's set to dark).
class ThemeController extends ValueNotifier<ThemeMode> {
  ThemeController(this._prefs) : super(_read(_prefs));

  final SharedPreferences _prefs;

  static ThemeMode _read(SharedPreferences prefs) =>
      switch (prefs.getString(StorageKeys.themeMode)) {
        'dark' => ThemeMode.dark,
        'system' => ThemeMode.system,
        _ => ThemeMode.light,
      };

  Future<void> setMode(ThemeMode mode) async {
    value = mode;
    await _prefs.setString(StorageKeys.themeMode, mode.name);
  }
}