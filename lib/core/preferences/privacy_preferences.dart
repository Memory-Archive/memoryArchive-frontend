import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/storage_keys.dart';

/// Who can see a memory. The values are what the backend accepts for
/// `visibility` on `POST /memories` (`private` is its default).
enum MemoryVisibility {
  private('private', 'Private', 'Only you'),
  friends('friends', 'Friends', 'You and your friends');

  const MemoryVisibility(this.apiValue, this.label, this.description);

  final String apiValue;
  final String label;
  final String description;

  static MemoryVisibility fromApi(String? value) =>
      MemoryVisibility.values.firstWhere((v) => v.apiValue == value, orElse: () => MemoryVisibility.private);
}

/// Settings → Privacy, saved on this phone. "Default visibility for new
/// memories": New memory starts with it.
class PrivacyPreferences extends ChangeNotifier {
  PrivacyPreferences(this._prefs)
      : _defaultVisibility = MemoryVisibility.fromApi(_prefs.getString(StorageKeys.defaultMemoryVisibility));

  final SharedPreferences _prefs;
  MemoryVisibility _defaultVisibility;

  MemoryVisibility get defaultVisibility => _defaultVisibility;

  Future<void> setDefaultVisibility(MemoryVisibility visibility) async {
    if (visibility == _defaultVisibility) return;
    _defaultVisibility = visibility;
    notifyListeners();
    await _prefs.setString(StorageKeys.defaultMemoryVisibility, visibility.apiValue);
  }
}
