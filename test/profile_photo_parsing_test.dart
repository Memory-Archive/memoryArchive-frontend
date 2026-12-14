import 'package:dawenha/core/constants/env.dart';
import 'package:dawenha/core/networking/media_url.dart';
import 'package:dawenha/features/auth/data/models/user_dto.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('UserDto photoUrl', () {
    test('reads photoUrl or photo_url and keeps it through the cache', () {
      final camel = UserDto.fromJson({'id': 'u1', 'username': 'sara', 'email': 's@e.com', 'photoUrl': '/uploads/a.jpg'});
      final snake = UserDto.fromJson({'id': 'u1', 'username': 'sara', 'email': 's@e.com', 'photo_url': '/uploads/b.jpg'});
      expect(camel.photoUrl, '/uploads/a.jpg');
      expect(snake.photoUrl, '/uploads/b.jpg');

      final again = UserDto.fromJson(UserDto.fromEntity(camel.toEntity()).toJson());
      expect(again.photoUrl, '/uploads/a.jpg');
      expect(again.toEntity().hasPhoto, isTrue);
    });

    test('no photo', () {
      final user = UserDto.fromJson({'id': 'u1', 'username': 'sara', 'email': 's@e.com', 'photoUrl': null}).toEntity();
      expect(user.photoUrl, isNull);
      expect(user.hasPhoto, isFalse);
    });
  });

  group('resolveMediaUrl', () {
    test('puts the API address in front of a server path', () {
      expect(resolveMediaUrl('/uploads/a.jpg'), '${Env.apiBaseUrl}/uploads/a.jpg');
      expect(resolveMediaUrl('uploads/a.jpg'), '${Env.apiBaseUrl}/uploads/a.jpg');
    });

    test('leaves full URLs and assets alone', () {
      expect(resolveMediaUrl('https://cdn.example.com/a.jpg'), 'https://cdn.example.com/a.jpg');
      expect(resolveMediaUrl('assets/images/sample_memory_1.jpeg'), 'assets/images/sample_memory_1.jpeg');
    });

    test('empty means no photo', () {
      expect(resolveMediaUrl(null), isNull);
      expect(resolveMediaUrl('  '), isNull);
    });
  });
}
