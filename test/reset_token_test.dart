import 'package:dawenha/features/auth/domain/entities/reset_token.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ResetToken.parse', () {
    test('reads the token from a path link', () {
      expect(ResetToken.parse('http://localhost:3000/reset-password?token=Ab_c-1'), 'Ab_c-1');
    });

    test('reads the token from a hash route link', () {
      expect(ResetToken.parse('http://localhost:3000/#/reset-password?token=Ab_c-1'), 'Ab_c-1');
    });

    test('accepts a bare token and trims it', () {
      expect(ResetToken.parse('  Ab_c-1 '), 'Ab_c-1');
    });

    test('rejects empty text, a link without a token, and text with spaces', () {
      expect(ResetToken.parse(''), isNull);
      expect(ResetToken.parse('http://localhost:3000/reset-password?token='), isNull);
      expect(ResetToken.parse('hello there'), isNull);
    });
  });
}
