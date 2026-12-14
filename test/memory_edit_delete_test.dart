import 'package:dawenha/core/constants/app_strings.dart';
import 'package:dawenha/core/networking/api_error.dart';
import 'package:dawenha/features/memories/data/models/memory_dto.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('memory media ids', () {
    test('photo ids line up with photo urls, cover first', () {
      final memory = MemoryDto.fromJson({
        'id': 'm1',
        'title': 'Trip',
        'memoryDate': '2026-11-08',
        'mediaAssets': [
          {'id': 'a', 'secureUrl': 'https://x/a.jpg', 'isCover': false},
          {'id': 'b', 'secureUrl': 'https://x/b.jpg', 'isCover': true},
        ],
      }).toEntity();
      expect(memory.photos, ['https://x/b.jpg', 'https://x/a.jpg']);
      expect(memory.photoIds, ['b', 'a']);
    });

    test('no ids when a photo has none', () {
      final memory = MemoryDto.fromJson({
        'id': 'm1',
        'title': 'Trip',
        'memoryDate': '2026-11-08',
        'media': [
          {'url': 'https://x/a.jpg'},
        ],
      }).toEntity();
      expect(memory.photos, hasLength(1));
      expect(memory.photoIds, isEmpty);
    });
  });

  group('busy database (503)', () {
    test("shows the backend's own message", () {
      final error = ApiError.fromResponse(503, {'message': 'This item is busy right now. Please try again in a moment.'});
      expect(error.type, ApiErrorType.server);
      expect(error.message, 'This item is busy right now. Please try again in a moment.');
    });

    test('other server errors stay generic', () {
      final error = ApiError.fromResponse(500, {'message': 'Internal server error'});
      expect(error.message, AppStrings.genericError);
    });
  });
}
