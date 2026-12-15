import 'package:dawenha/core/helpers/date_format.dart';
import 'package:dawenha/core/networking/api_result.dart';
import 'package:dawenha/features/auth/data/models/user_dto.dart';
import 'package:dawenha/features/memories/data/data_sources/mock_memories_remote_data_source.dart';
import 'package:dawenha/features/memories/data/repositories/memories_repository_impl.dart';
import 'package:dawenha/features/profile/data/data_sources/profile_remote_data_source.dart';
import 'package:dawenha/features/profile/data/repositories/profile_repository_impl.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_auth_repository.dart';

void main() {
  group('On this day (DAW-52)', () {
    test('finds memories from this month and day in earlier years', () async {
      final repo = MemoriesRepositoryImpl(MockMemoriesRemoteDataSource());
      final result = await repo.getOnThisDay();
      expect(result, isA<ApiSuccess<dynamic>>());
      final titles = (result as ApiSuccess).data.map((m) => m.title).toList();
      expect(titles, contains('Dahab with the cousins'));
      expect(titles, isNot(contains('Corniche at sunset')));
    });

    test('nothing for a day without memories', () async {
      final items = await MockMemoriesRemoteDataSource().getOnThisDay(AppDateFormat.apiDate(DateTime(2001, 2, 30)));
      expect(items, isEmpty);
    });
  });

  group('Delete account (DAW-51)', () {
    ProfileRepositoryImpl repo() => ProfileRepositoryImpl(
          MockProfileRemoteDataSource(() => UserDto.fromJson(const {'id': 'u1', 'username': 'sara.h', 'email': 'sara@example.com'})),
          FakeAuthRepository(),
        );

    test('a wrong password shows under the password field', () async {
      final result = await repo().deleteAccount(password: 'wrong');
      expect(result, isA<ApiFailure<bool>>());
      expect((result as ApiFailure).error.fieldErrors['password'], 'Your password is incorrect');
    });

    test('the right password deletes the account', () async {
      expect(await repo().deleteAccount(password: 'Password123'), isA<ApiSuccess<bool>>());
    });
  });
}
