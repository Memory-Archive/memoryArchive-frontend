import 'package:dawenha/core/networking/api_result.dart';
import 'package:dawenha/core/session/app_user.dart';
import 'package:dawenha/features/auth/domain/repositories/auth_repository.dart';

/// Hand-written fake for cubit and widget tests: returns the results set on
/// it and records the calls.
class FakeAuthRepository implements AuthRepository {
  ApiResult<bool> forgotResult = const ApiSuccess(true);
  ApiResult<bool> resetResult = const ApiSuccess(true);

  final List<String> forgotEmails = [];
  final List<({String token, String password})> resetCalls = [];

  @override
  Future<ApiResult<bool>> forgotPassword(String email) async {
    forgotEmails.add(email);
    return forgotResult;
  }

  @override
  Future<ApiResult<bool>> resetPassword({required String token, required String password}) async {
    resetCalls.add((token: token, password: password));
    return resetResult;
  }

  @override
  Future<ApiResult<AppUser>> login({required String email, required String password}) =>
      throw UnimplementedError();

  @override
  Future<ApiResult<AppUser>> register({
    required String username,
    required String email,
    required String password,
  }) =>
      throw UnimplementedError();

  @override
  Future<void> restoreSession() async {}

  @override
  Future<void> logout() async {}

  @override
  Future<void> saveUser(AppUser user) async {}
}
