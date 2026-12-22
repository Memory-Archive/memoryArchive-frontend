import 'dart:async';

import 'package:dawenha/core/constants/app_strings.dart';
import 'package:dawenha/core/networking/api_error.dart';
import 'package:dawenha/core/networking/api_result.dart';
import 'package:dawenha/core/networking/paged.dart';
import 'package:dawenha/features/memories/data/data_sources/mock_memories_remote_data_source.dart';
import 'package:dawenha/features/memories/data/models/memory_dto.dart';
import 'package:dawenha/features/memories/data/repositories/memories_repository_impl.dart';
import 'package:dawenha/features/memories/domain/entities/memory.dart';
import 'package:dawenha/features/memories/domain/entities/memory_search_hit.dart';
import 'package:dawenha/features/memories/domain/repositories/memories_repository.dart';
import 'package:dawenha/features/timeline/presentation/cubit/memory_search_cubit.dart';
import 'package:dawenha/features/timeline/presentation/widgets/memory_search_results.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Records every search and answers with [next] (or waits for [gate]). The
/// keyword search (`GET /memories?q=`) answers with [keywordNext].
class _FakeMemories implements MemoriesRepository {
  final List<({String query, DateTime? from, DateTime? to})> calls = [];
  final List<({String? query, DateTime? from, DateTime? to})> keywordCalls = [];
  ApiResult<List<MemorySearchHit>> next = const ApiSuccess([]);
  ApiResult<Paged<Memory>> keywordNext = const ApiSuccess(Paged(items: [], page: 1, totalPages: 1, total: 0));
  Completer<void>? gate;

  @override
  Future<ApiResult<Paged<Memory>>> getPage({
    int page = 1,
    int limit = 20,
    MemorySort sort = MemorySort.newest,
    String? placeId,
    bool favouritesOnly = false,
    String? query,
    DateTime? from,
    DateTime? to,
  }) async {
    keywordCalls.add((query: query, from: from, to: to));
    return keywordNext;
  }

  @override
  Future<ApiResult<List<MemorySearchHit>>> search(String query, {DateTime? from, DateTime? to, int limit = 20}) async {
    calls.add((query: query, from: from, to: to));
    final answer = next;
    if (gate != null) await gate!.future;
    return answer;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

Memory _memory(String id, {String title = 'Dahab with the cousins', String? note}) => Memory(
      id: id,
      title: title,
      memoryDate: DateTime(2023, 12, 3),
      description: note,
      placeName: 'Blue Hole, Dahab',
    );

void main() {

  group('GET /memories/search parsing', () {
    test('reads items with their score, best first, without meta', () {
      final hits = parseMemorySearch({
        'items': [
          {'id': 'm1', 'title': 'Sunset swim', 'memoryDate': '2023-12-03', 'score': 0.94, 'place': {'name': 'Dahab'}},
          {'id': 'm2', 'title': 'Corniche', 'memoryDate': '2024-11-09', 'score': '0.87'},
        ],
      });
      expect(hits.map((h) => h.$1.id), ['m1', 'm2']);
      expect(hits.first.$2, 0.94);
      expect(hits.last.$2, 0.87);
      expect(hits.first.$1.placeName, 'Dahab');
    });

    test('an empty answer is no results', () {
      expect(parseMemorySearch({'items': <Object>[]}), isEmpty);
    });

    test('percent rounds the score', () {
      expect(MemorySearchHit(memory: _memory('a'), score: .936).percent, 94);
      expect(MemorySearchHit(memory: _memory('a')).percent, isNull);
    });
  });

  group('mock search (USE_MOCK=true)', () {
    test('finds memories by words in the title, note or place, best match first', () async {
      final repo = MemoriesRepositoryImpl(MockMemoriesRemoteDataSource());
      final result = await repo.search('sunset at the corniche');
      final hits = (result as ApiSuccess<List<MemorySearchHit>>).data;
      expect(hits, isNotEmpty);
      expect(hits.first.memory.title, 'Corniche at sunset');
      expect(hits.first.score, greaterThanOrEqualTo(.80));
    });

    test('keyword search (GET /memories?q=) finds words in the title or note', () async {
      final repo = MemoriesRepositoryImpl(MockMemoriesRemoteDataSource());
      final result = await repo.getPage(query: 'corniche');
      final titles = (result as ApiSuccess<Paged<Memory>>).data.items.map((m) => m.title);
      expect(titles, contains('Corniche at sunset'));
      expect(titles, isNot(contains('Last summer swim')));
    });

    test('a date range leaves out memories outside it', () async {
      final repo = MemoriesRepositoryImpl(MockMemoriesRemoteDataSource());
      final result = await repo.search('corniche', from: DateTime(1990), to: DateTime(1990, 12, 31));
      expect((result as ApiSuccess<List<MemorySearchHit>>).data, isEmpty);
    });
  });

  group('MemorySearchCubit', () {
    late _FakeMemories repo;
    late MemorySearchCubit cubit;

    setUp(() {
      repo = _FakeMemories();
      cubit = MemorySearchCubit(repo, debounce: const Duration(milliseconds: 20));
    });

    tearDown(() => cubit.close());

    test('typing a sentence sends one request, after the pause', () async {
      repo.next = ApiSuccess([MemorySearchHit(memory: _memory('m1'), score: .9)]);
      cubit
        ..type('beach')
        ..type('beach sun')
        ..type('beach sunsets');
      expect(cubit.state.status, MemorySearchStatus.searching);
      expect(repo.calls, isEmpty);
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(repo.calls.map((c) => c.query), ['beach sunsets']);
      expect(cubit.state.status, MemorySearchStatus.results);
      expect(cubit.state.hits.single.memory.id, 'm1');
    });

    test('one letter is not searched, and the timeline stays', () async {
      cubit.type('b');
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(repo.calls, isEmpty);
      expect(cubit.state.status, MemorySearchStatus.idle);
      expect(cubit.state.active, isTrue);
    });

    test('a year chip searches that year only; Any time clears it', () async {
      cubit
        ..type('cousins')
        ..submit();
      await Future<void>.delayed(Duration.zero);
      cubit.setYear(2023);
      await Future<void>.delayed(Duration.zero);
      expect(repo.calls.last.from, DateTime(2023));
      expect(repo.calls.last.to, DateTime(2023, 12, 31));
      cubit.setYear(null);
      await Future<void>.delayed(Duration.zero);
      expect(repo.calls.last.from, isNull);
    });

    group('AI service down (503): keyword fallback, DAW-192', () {
      setUp(() => repo.next = ApiFailure(ApiError.fromResponse(503, {'message': 'Search is unavailable'})));

      test('shows keyword matches for the same words and year', () async {
        repo.keywordNext = ApiSuccess(Paged(items: [_memory('k1')], page: 1, totalPages: 1, total: 1));
        cubit
          ..setYear(2023)
          ..type('  dahab  ')
          ..submit();
        await Future<void>.delayed(Duration.zero);
        expect(cubit.state.status, MemorySearchStatus.results);
        expect(cubit.state.keywordMatches, isTrue);
        expect(cubit.state.hits.single.memory.id, 'k1');
        expect(cubit.state.hits.single.score, isNull);
        expect(repo.keywordCalls.single.query, 'dahab');
        expect(repo.keywordCalls.single.from, DateTime(2023));
        expect(repo.keywordCalls.single.to, DateTime(2023, 12, 31));
      });

      test('no keyword matches shows the usual no results', () async {
        cubit
          ..type('volcano')
          ..submit();
        await Future<void>.delayed(Duration.zero);
        expect(cubit.state.status, MemorySearchStatus.results);
        expect(cubit.state.hits, isEmpty);
      });

      test('a query longer than 200 characters is cut for the keyword search', () async {
        cubit
          ..type('a' * 300)
          ..submit();
        await Future<void>.delayed(Duration.zero);
        expect(repo.keywordCalls.single.query!.length, 200);
      });

      test('if the keyword search fails too, Try again shows its error', () async {
        repo.keywordNext = ApiFailure(ApiError.fromResponse(500, {'message': 'Something broke'}));
        cubit
          ..type('sea')
          ..submit();
        await Future<void>.delayed(Duration.zero);
        expect(cubit.state.status, MemorySearchStatus.failure);
        expect(cubit.state.error, AppStrings.genericError); // a 500's text is never shown
      });

      test('semantic search working again clears the keyword note', () async {
        repo.keywordNext = ApiSuccess(Paged(items: [_memory('k1')], page: 1, totalPages: 1, total: 1));
        cubit
          ..type('sea')
          ..submit();
        await Future<void>.delayed(Duration.zero);
        expect(cubit.state.keywordMatches, isTrue);
        repo.next = ApiSuccess([MemorySearchHit(memory: _memory('s1'), score: .9)]);
        cubit.retry();
        await Future<void>.delayed(Duration.zero);
        expect(cubit.state.keywordMatches, isFalse);
        expect(cubit.state.hits.single.memory.id, 's1');
      });
    });

    test('other failures still show the error with Try again, no fallback', () async {
      for (final error in [
        ApiError.fromResponse(500, {'message': 'Server error'}),
        ApiError.fromResponse(429, {'message': 'Too many searches'}),
      ]) {
        repo.next = ApiFailure(error);
        cubit
          ..type('sea ${error.statusCode}')
          ..submit();
        await Future<void>.delayed(Duration.zero);
        expect(cubit.state.status, MemorySearchStatus.failure);
        expect(cubit.state.error, error.message);
      }
      expect(repo.keywordCalls, isEmpty);
    });

    test('an older answer never replaces a newer one', () async {
      repo
        ..gate = Completer<void>()
        ..next = ApiSuccess([MemorySearchHit(memory: _memory('old'))]);
      cubit
        ..type('old words')
        ..submit();
      await Future<void>.delayed(Duration.zero);
      repo
        ..gate = null
        ..next = ApiSuccess([MemorySearchHit(memory: _memory('new'))]);
      cubit
        ..type('new words')
        ..submit();
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state.hits.single.memory.id, 'new');
    });

    test('small words are not highlighted', () {
      const state = MemorySearchState(query: 'Sunset by the sea, with the cousins');
      expect(state.words, ['sunset', 'sea', 'cousins']);
    });

    test('Cancel empties the search', () async {
      cubit
        ..type('sea')
        ..clear();
      expect(cubit.state.active, isFalse);
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(repo.calls, isEmpty);
    });
  });

  group('results list', () {
    Future<void> pump(WidgetTester tester, MemorySearchState state, {VoidCallback? onRetry, ValueChanged<MemorySearchHit>? onOpen}) =>
        tester.pumpWidget(MaterialApp(
          theme: ThemeData(brightness: Brightness.dark),
          home: Scaffold(
            body: SizedBox(
              height: 600,
              child: MemorySearchResults(state: state, onRetry: onRetry ?? () {}, onOpen: onOpen ?? (_) {}),
            ),
          ),
        ));

    testWidgets('shows the count, the match and opens a memory', (tester) async {
      MemorySearchHit? opened;
      final hit = MemorySearchHit(memory: _memory('m1', note: 'Drove to the Blue Hole at sunrise'), score: .94);
      await pump(
        tester,
        MemorySearchState(status: MemorySearchStatus.results, query: 'sunrise dives', hits: [hit, MemorySearchHit(memory: _memory('m2', title: 'Solo weekend'), score: .81)]),
        onOpen: (h) => opened = h,
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('2 stars'), findsOneWidget);
      expect(find.textContaining('feel like this'), findsOneWidget);
      expect(find.text('94%'), findsOneWidget);
      expect(find.text('81%'), findsOneWidget);
      expect(find.textContaining('3 DEC 2023 · BLUE HOLE, DAHAB'), findsWidgets);
      await tester.tap(find.text('Dahab with the cousins'));
      expect(opened, same(hit));
    });

    testWidgets('keyword matches say so and are newest first', (tester) async {
      await pump(
        tester,
        MemorySearchState(
          status: MemorySearchStatus.results,
          query: 'dahab',
          keywordMatches: true,
          hits: [MemorySearchHit(memory: _memory('k1'))],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('match'), findsWidgets);
      expect(find.textContaining('Showing keyword matches'), findsOneWidget);
      expect(find.text('Newest first'), findsOneWidget);
      expect(find.text('Best match'), findsNothing);
    });

    testWidgets('no results invites other words', (tester) async {
      await pump(tester, const MemorySearchState(status: MemorySearchStatus.results, query: 'volcano'));
      await tester.pumpAndSettle();
      expect(find.text('No stars feel like that'), findsOneWidget);
    });

    testWidgets('a failure offers Try again', (tester) async {
      var retried = false;
      await pump(
        tester,
        const MemorySearchState(status: MemorySearchStatus.failure, query: 'sea', error: AppStrings.aiUnavailable),
        onRetry: () => retried = true,
      );
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.aiUnavailable), findsOneWidget);
      await tester.tap(find.text('Try again'));
      expect(retried, isTrue);
    });
  });
}
