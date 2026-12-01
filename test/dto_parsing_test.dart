import 'package:dawenha/core/networking/paged.dart';
import 'package:dawenha/features/memories/data/models/memory_dto.dart';
import 'package:dawenha/features/memories/domain/entities/memory.dart';
import 'package:dawenha/features/places/data/models/place_dto.dart';
import 'package:dawenha/features/places/domain/entities/place.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('GET /memories page', () {
    test('reads items, the place relation and meta', () {
      final page = parseMemoryPage({
        'items': [
          {
            'id': '0b8e6c5e-1111-4a5b-9c9d-000000000001',
            'title': 'Corniche at sunset',
            'description': null,
            'memoryDate': '2026-11-08',
            'memoryTime': '17:42:00',
            'placeId': 'p1',
            'place': {'id': 'p1', 'name': 'Alexandria Corniche', 'address': 'Alexandria', 'latitude': 31.2, 'longitude': 29.9},
            'isFavourite': true,
            'visibility': 'private',
            'tags': [
              {'id': 't1', 'name': 'sea'},
            ],
          },
        ],
        'meta': {'page': 1, 'limit': 20, 'total': 41, 'totalPages': 3},
      });

      expect(page.total, 41);
      expect(page.hasMore, isTrue);
      final memory = page.items.single.toEntity();
      expect(memory.memoryDate, DateTime(2026, 11, 8));
      expect(memory.memoryTime, '17:42');
      expect(memory.placeName, 'Alexandria Corniche');
      expect(memory.isFavourite, isTrue);
      expect(memory.tags, ['sea']);
    });
  });

  test('memory input uses the backend formats', () {
    final json = memoryInputToJson(MemoryInput(
      title: '  Corniche ',
      memoryDate: DateTime(2026, 1, 5),
      memoryTime: '09:05',
      description: '   ',
    ));
    expect(json['title'], 'Corniche');
    expect(json['memoryDate'], '2026-01-05');
    expect(json['memoryTime'], '09:05:00');
    expect(json['description'], isNull);
  });

  test('saved place with its place', () {
    final saved = parseSavedPlace({
      'savedPlace': {
        'id': 's1',
        'placeId': 'p1',
        'notes': 'Go early',
        'status': 'planned',
        'isFavourite': false,
        'place': {'id': 'p1', 'name': 'Siwa Oasis', 'latitude': '29.2032', 'longitude': 25.5195},
      },
    });
    expect(saved.status, PlaceStatus.planned);
    expect(saved.status.label, 'Want to visit');
    expect(saved.place.latitude, closeTo(29.2032, 1e-9));
  });

  test('a plain list is one page', () {
    final page = parsePaged<String>([
      {'v': 'a'},
      {'v': 'b'},
    ], (json) => json['v'] as String, 'test');
    expect(page.items, ['a', 'b']);
    expect(page.hasMore, isFalse);
  });
}
