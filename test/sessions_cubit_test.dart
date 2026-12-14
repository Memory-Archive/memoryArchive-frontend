import 'package:dawenha/core/networking/api_error.dart';
import 'package:dawenha/core/networking/api_result.dart';
import 'package:dawenha/features/sessions/domain/entities/device_session.dart';
import 'package:dawenha/features/sessions/domain/repositories/sessions_repository.dart';
import 'package:dawenha/features/sessions/presentation/cubit/sessions_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeSessionsRepository implements SessionsRepository {
  ApiResult<List<DeviceSession>> listResult = ApiSuccess([
    const DeviceSession(id: 'here', deviceName: 'Dawenha app (android)', isCurrent: true),
    const DeviceSession(id: 'laptop', deviceName: 'Dawenha app (web)'),
    const DeviceSession(id: 'iphone', deviceName: 'Dawenha app (iOS)'),
  ]);

  /// Session ids whose sign out fails; `*` makes every one answer 501.
  Set<String> failing = {};
  final List<String> signedOut = [];

  @override
  Future<ApiResult<List<DeviceSession>>> getSessions() async => listResult;

  @override
  Future<ApiResult<bool>> signOut(String sessionId) async {
    if (failing.contains('*')) return ApiFailure(ApiError.fromResponse(501, {'message': 'Not implemented'}));
    if (failing.contains(sessionId)) return ApiFailure(ApiError.fromResponse(500, {'message': 'boom'}));
    signedOut.add(sessionId);
    return const ApiSuccess(true);
  }
}

void main() {
  late _FakeSessionsRepository repository;
  late SessionsCubit cubit;

  setUp(() {
    repository = _FakeSessionsRepository();
    cubit = SessionsCubit(repository);
  });

  tearDown(() => cubit.close());

  test('loads the sessions', () async {
    await cubit.load();
    expect(cubit.state.status, SessionsStatus.ready);
    expect(cubit.state.sessions, hasLength(3));
    expect(cubit.state.others.map((s) => s.id), ['laptop', 'iphone']);
    expect(cubit.state.canSignOutOthers, isTrue);
  });

  test('501 shows coming soon', () async {
    repository.listResult = ApiFailure(ApiError.fromResponse(501, {'message': 'Not implemented'}));
    await cubit.load();
    expect(cubit.state.status, SessionsStatus.comingSoon);
  });

  test('another error shows the failure state', () async {
    repository.listResult = ApiFailure(ApiError.fromResponse(500, {}));
    await cubit.load();
    expect(cubit.state.status, SessionsStatus.failure);
  });

  test('sign out one device removes it', () async {
    await cubit.load();
    await cubit.signOut(cubit.state.sessions[1]);
    expect(repository.signedOut, ['laptop']);
    expect(cubit.state.sessions.map((s) => s.id), ['here', 'iphone']);
    expect(cubit.state.message, contains('Signed out of'));
  });

  test('this device is never signed out from the list', () async {
    await cubit.load();
    await cubit.signOut(cubit.state.sessions.first);
    expect(repository.signedOut, isEmpty);
  });

  test('sign out all other devices keeps only this one', () async {
    await cubit.load();
    await cubit.signOutOthers();
    expect(repository.signedOut, ['laptop', 'iphone']);
    expect(cubit.state.sessions.map((s) => s.id), ['here']);
    expect(cubit.state.message, 'Signed out of 2 other devices.');
    expect(cubit.state.signingOutOthers, isFalse);
  });

  test('a failure keeps that device and says so', () async {
    repository.failing = {'iphone'};
    await cubit.load();
    await cubit.signOutOthers();
    expect(cubit.state.sessions.map((s) => s.id), ['here', 'iphone']);
    expect(cubit.state.message, contains("1 couldn't be signed out"));
  });

  test('501 stops after the first try and shows coming soon', () async {
    repository.failing = {'*'};
    await cubit.load();
    await cubit.signOutOthers();
    expect(cubit.state.sessions, hasLength(3));
    expect(cubit.state.message, SessionsCubit.comingSoonMessage);
  });

  test("won't sign out all others if this device isn't known", () async {
    repository.listResult = const ApiSuccess([
      DeviceSession(id: 'a', deviceName: 'One'),
      DeviceSession(id: 'b', deviceName: 'Two'),
    ]);
    await cubit.load();
    expect(cubit.state.knowsCurrent, isFalse);
    expect(cubit.state.canSignOutOthers, isFalse);
    await cubit.signOutOthers();
    expect(repository.signedOut, isEmpty);
  });
}
