import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/storage_keys.dart';

/// A memory the user started but didn't save.
///
/// Drafts are kept on this phone only (decided for semester 1: no database
/// change). Photos are saved as file paths, so a draft can show them again
/// as long as the files are still on the phone (not possible on the web).
class MemoryDraft {
  const MemoryDraft({
    required this.id,
    required this.updatedAt,
    this.title = '',
    this.description = '',
    this.memoryDate,
    this.memoryTime,
    this.placeId,
    this.placeName,
    this.photoPaths = const [],
    this.photoCount = 0,
  });

  factory MemoryDraft.fromJson(Map<String, dynamic> json) => MemoryDraft(
        id: json['id'] as String,
        updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ?? DateTime.now(),
        title: json['title'] as String? ?? '',
        description: json['description'] as String? ?? '',
        memoryDate: DateTime.tryParse(json['memoryDate'] as String? ?? ''),
        memoryTime: json['memoryTime'] as String?,
        placeId: json['placeId'] as String?,
        placeName: json['placeName'] as String?,
        photoPaths: [for (final p in (json['photoPaths'] as List? ?? const [])) p.toString()],
        photoCount: json['photoCount'] as int? ?? 0,
      );

  final String id;
  final DateTime updatedAt;
  final String title;
  final String description;
  final DateTime? memoryDate;
  final String? memoryTime;
  final String? placeId;
  final String? placeName;
  final List<String> photoPaths;

  /// Photos in the draft (on the web they can't be kept, only counted).
  final int photoCount;

  bool get isEmpty =>
      title.trim().isEmpty && description.trim().isEmpty && photoCount == 0 && placeId == null;

  /// What's still needed before it can be saved ("Needs a date").
  List<String> get missing => [
        if (title.trim().isEmpty) 'a title',
        if (memoryDate == null) 'a date',
      ];

  Map<String, dynamic> toJson() => {
        'id': id,
        'updatedAt': updatedAt.toIso8601String(),
        'title': title,
        'description': description,
        'memoryDate': memoryDate?.toIso8601String(),
        'memoryTime': memoryTime,
        'placeId': placeId,
        'placeName': placeName,
        'photoPaths': photoPaths,
        'photoCount': photoCount,
      };
}

/// Saves drafts in shared preferences. Screens listen to it, so the Home
/// banner and the Drafts list update right away.
class MemoryDraftsStore extends ChangeNotifier {
  MemoryDraftsStore(this._prefs) {
    _drafts = _read();
  }

  final SharedPreferences _prefs;
  late List<MemoryDraft> _drafts;

  /// Newest first.
  List<MemoryDraft> get drafts => List.unmodifiable(_drafts);
  int get count => _drafts.length;

  MemoryDraft? byId(String id) {
    for (final draft in _drafts) {
      if (draft.id == id) return draft;
    }
    return null;
  }

  static String newId() => 'draft-${DateTime.now().microsecondsSinceEpoch}';

  Future<void> save(MemoryDraft draft) async {
    _drafts.removeWhere((d) => d.id == draft.id);
    if (!draft.isEmpty) _drafts.insert(0, draft);
    await _write();
  }

  Future<void> delete(String id) async {
    _drafts.removeWhere((d) => d.id == id);
    await _write();
  }

  /// Removes every draft on this phone (after deleting the account).
  Future<void> clear() async {
    _drafts.clear();
    await _write();
  }

  List<MemoryDraft> _read() {
    final raw = _prefs.getString(StorageKeys.memoryDrafts);
    if (raw == null) return [];
    try {
      final list = jsonDecode(raw) as List;
      return [
        for (final item in list)
          if (item is Map) MemoryDraft.fromJson(Map<String, dynamic>.from(item)),
      ]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    } catch (error) {
      if (kDebugMode) debugPrint('Could not read drafts: $error');
      return [];
    }
  }

  Future<void> _write() async {
    await _prefs.setString(
      StorageKeys.memoryDrafts,
      jsonEncode([for (final d in _drafts) d.toJson()]),
    );
    notifyListeners();
  }
}
