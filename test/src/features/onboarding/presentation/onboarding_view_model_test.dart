import 'package:flutter_test/flutter_test.dart';
import 'package:immichtv/src/core/domain/entities/authenticated_session.dart';
import 'package:immichtv/src/core/domain/entities/immich_auth_method.dart';
import 'package:immichtv/src/core/domain/repositories/auth_repository.dart';
import 'package:immichtv/src/core/domain/repositories/server_repository.dart';
import 'package:immichtv/src/core/errors/app_exception.dart';
import 'package:immichtv/src/features/onboarding/presentation/view_models/onboarding_view_model.dart';

import '../../../../support/tv_harness.dart';

void main() {
  OnboardingViewModel viewModel(_Auth auth) =>
      OnboardingViewModel(authRepository: auth, serverRepository: _NoServer());

  test('a password profile keeps only the password', () async {
    final auth = _Auth();
    final vm = viewModel(auth);
    addTearDown(vm.close);

    final error = await vm.saveProfile(
      session: demoSession(),
      password: 'secret',
      apiKey: 'left-over-key',
      pin: '1234',
    );

    expect(error, isNull);
    expect(auth.password, 'secret');
    expect(auth.apiKey, isNull);
    expect(auth.pin, '1234');
  });

  test('an API key profile keeps only the trimmed key', () async {
    final auth = _Auth();
    final vm = viewModel(auth);
    addTearDown(vm.close);
    final session = AuthenticatedSession(
      serverConfig: demoSession().serverConfig,
      accessToken: 'key',
      user: demoSession().user,
      authMethod: ImmichAuthMethod.apiKey,
    );

    await vm.saveProfile(
      session: session,
      password: 'left-over-password',
      apiKey: '  key  ',
    );

    expect(auth.password, isNull);
    expect(auth.apiKey, 'key');
  });

  test('a storage failure comes back as a message', () async {
    final vm = viewModel(_Auth(fail: true));
    addTearDown(vm.close);

    final error = await vm.saveProfile(
      session: demoSession(),
      password: 'secret',
      apiKey: '',
    );

    expect(error, 'Secure storage is unavailable.');
  });
}

class _Auth implements AuthRepository {
  _Auth({this.fail = false});

  final bool fail;
  String? password;
  String? apiKey;
  String? pin;

  @override
  Future<void> saveProfile({
    required AuthenticatedSession session,
    String? password,
    String? apiKey,
    String? pin,
  }) async {
    if (fail) throw const AppException('Secure storage is unavailable.');
    this.password = password;
    this.apiKey = apiKey;
    this.pin = pin;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NoServer implements ServerRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
