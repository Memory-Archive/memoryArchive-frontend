import 'package:dawenha/features/memories/domain/entities/memory.dart';
import 'package:dawenha/features/places/domain/entities/then_now_pair.dart';
import 'package:flutter_test/flutter_test.dart';

Memory _memory(String id, DateTime date, {String? placeId = 'p1', List<String> photos = const ['a.jpg']}) =>
    Memory(id: id, title: id, memoryDate: date, placeId: placeId, photos: photos.map((p) => '$id/$p').toList());

void main() {
  group('ThenNowPair', () {
    test('pairs the oldest and newest photo from different memories', () {
      final pair = ThenNowPair.find([
        _memory('new', DateTime(2026, 6, 1)),
        _memory('old', DateTime(2023, 6, 1)),
        _memory('mid', DateTime(2025, 1, 1)),
      ]);
      expect(pair, isNotNull);
      expect(pair!.then.memoryId, 'old');
      expect(pair.now.memoryId, 'new');
    });

    test('two memories on different days are enough, even a day apart', () {
      expect(ThenNowPair.find([_memory('a', DateTime(2026, 6, 1)), _memory('b', DateTime(2026, 6, 2))]), isNotNull);
    });

    test('no pair from one memory, however many photos it has', () {
      expect(ThenNowPair.find([_memory('a', DateTime(2026, 6, 1), photos: const ['1.jpg', '2.jpg', '3.jpg'])]), isNull);
    });

    test('no pair when every memory is from the same day', () {
      expect(ThenNowPair.find([_memory('a', DateTime(2026, 6, 1)), _memory('b', DateTime(2026, 6, 1))]), isNull);
    });

    test('no pair with fewer than two photos', () {
      expect(ThenNowPair.find([_memory('a', DateTime(2020, 1, 1))]), isNull);
      expect(ThenNowPair.find([_memory('a', DateTime(2020, 1, 1), photos: const [])]), isNull);
    });

    test('forPlaces finds one pair per place, biggest gap first', () {
      final pairs = ThenNowPair.forPlaces([
        _memory('a1', DateTime(2025, 1, 1), placeId: 'a'),
        _memory('a2', DateTime(2026, 1, 1), placeId: 'a'),
        _memory('b1', DateTime(2020, 1, 1), placeId: 'b'),
        _memory('b2', DateTime(2026, 1, 1), placeId: 'b'),
        _memory('c1', DateTime(2026, 1, 1), placeId: 'c'),
        _memory('c2', DateTime(2026, 1, 1), placeId: 'c'),
        _memory('none', DateTime(2010, 1, 1), placeId: null),
      ]);
      expect(pairs.map((p) => p.placeId), ['b', 'a']);
    });

    test('ofTheDay picks one pair and changes with the day', () {
      final pairs = ThenNowPair.forPlaces([
        _memory('a1', DateTime(2020, 1, 1), placeId: 'a'),
        _memory('a2', DateTime(2026, 1, 1), placeId: 'a'),
        _memory('b1', DateTime(2021, 1, 1), placeId: 'b'),
        _memory('b2', DateTime(2026, 1, 1), placeId: 'b'),
      ]);
      final day1 = ThenNowPair.ofTheDay(pairs, DateTime(2026, 12, 15));
      final day2 = ThenNowPair.ofTheDay(pairs, DateTime(2026, 12, 16));
      expect(day1, isNotNull);
      expect(day1!.placeId, isNot(day2!.placeId));
      expect(ThenNowPair.ofTheDay(const [], DateTime(2026, 12, 15)), isNull);
    });
  });
}
