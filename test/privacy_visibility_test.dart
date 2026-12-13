import 'package:dawenha/core/constants/storage_keys.dart';
import 'package:dawenha/core/preferences/privacy_preferences.dart';
import 'package:dawenha/features/memories/data/models/memory_dto.dart';
import 'package:dawenha/features/memories/domain/entities/memory.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('PrivacyPreferences', () {
    test('private by default', () async {
      SharedPreferences.setMockInitialValues({});
      final privacy = PrivacyPreferences(await SharedPreferences.getInstance());
      expect(privacy.defaultVisibility, MemoryVisibility.private);
    });

    test('saves the choice on the phone', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await PrivacyPreferences(prefs).setDefaultVisibility(MemoryVisibility.friends);
      expect(prefs.getString(StorageKeys.defaultMemoryVisibility), 'friends');
      expect(PrivacyPreferences(prefs).defaultVisibility, MemoryVisibility.friends);
    });

    test('an unknown saved value falls back to private', () async {
      SharedPreferences.setMockInitialValues({StorageKeys.defaultMemoryVisibility: 'public'});
      final privacy = PrivacyPreferences(await SharedPreferences.getInstance());
      expect(privacy.defaultVisibility, MemoryVisibility.private);
    });
  });

  group('POST /memories body', () {
    final date = DateTime(2026, 12, 13);

    test('sends visibility when set (New memory)', () {
      final body = memoryInputToJson(MemoryInput(title: 'Corniche', memoryDate: date, visibility: 'friends'));
      expect(body['visibility'], 'friends');
    });

    test('leaves it out when not set (Edit memory)', () {
      final body = memoryInputToJson(MemoryInput(title: 'Corniche', memoryDate: date));
      expect(body.containsKey('visibility'), isFalse);
    });
  });
}
