import 'package:flutter_test/flutter_test.dart';
import 'package:immichtv/src/core/domain/entities/authenticated_session.dart';
import 'package:immichtv/src/core/domain/entities/immich_auth_method.dart';
import 'package:immichtv/src/core/domain/repositories/auth_repository.dart';
import 'package:immichtv/src/core/domain/entities/server_config.dart';
import 'package:immichtv/src/core/domain/entities/server_validation_result.dart';
import 'package:immichtv/src/core/domain/repositories/server_repository.dart';
import 'package:immichtv/src/core/domain/repositories/sso_repository.dart';
import 'package:immichtv/src/core/errors/app_exception.dart';
import 'package:immichtv/src/features/onboarding/presentation/view_models/onboarding_state.dart';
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

  group('single sign-on', () {
    OnboardingViewModel ssoViewModel(_Sso sso) => OnboardingViewModel(
      authRepository: _Auth(),
      serverRepository: _Server(),
      ssoRepository: sso,
    );

    test('a validated server reports whether it offers SSO', () async {
      final vm = ssoViewModel(_Sso());
      addTearDown(vm.close);

      await vm.validateServer('photos.example.com');

      expect(vm.state.step, OnboardingStep.authMethod);
      expect(vm.state.sso.enabled, isTrue);
      expect(vm.state.sso.label, 'Login with Authentik');
    });

    test('a finished sign-in moves to the PIN step as an API key', () async {
      final sso = _Sso();
      final vm = ssoViewModel(sso);
      addTearDown(vm.close);
      await vm.validateServer('photos.example.com');

      final attempt = await vm.startSso();
      expect(vm.state.status, OnboardingStatus.signingIn);
      final session = await vm.finishSso(
        attempt!,
        Uri.parse('app.immich:///oauth-callback?code=1'),
      );

      expect(session?.accessToken, 'created-key');
      expect(vm.state.step, OnboardingStep.pin);
      expect(vm.state.status, OnboardingStatus.idle);
      expect(vm.state.authMethod, ImmichAuthMethod.apiKey);
      expect(vm.state.pendingSession, session);
    });

    test('closing the page returns to the choice without an error', () async {
      final vm = ssoViewModel(_Sso());
      addTearDown(vm.close);
      await vm.validateServer('photos.example.com');

      await vm.startSso();
      vm.cancelSso();

      expect(vm.state.step, OnboardingStep.authMethod);
      expect(vm.state.status, OnboardingStatus.idle);
      expect(vm.state.errorMessage, isNull);
    });

    test('a failed sign-in stays on the choice with the reason', () async {
      final vm = ssoViewModel(_Sso(finishError: 'Sign-in was cancelled.'));
      addTearDown(vm.close);
      await vm.validateServer('photos.example.com');

      final attempt = await vm.startSso();
      await vm.finishSso(attempt!, Uri.parse('app.immich:///oauth-callback'));

      expect(vm.state.step, OnboardingStep.authMethod);
      expect(vm.state.errorMessage, 'Sign-in was cancelled.');
    });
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

class _Server implements ServerRepository {
  @override
  Future<ServerValidationResult> validateServer(String rawInput) async =>
      ServerValidationResult(
        serverConfig: ServerConfig(
          rawInput: rawInput,
          serverUrl: Uri.parse('https://photos.example.com'),
          apiUrl: Uri.parse('https://photos.example.com/api'),
        ),
        pingPath: '/api/server/ping',
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Sso implements SsoRepository {
  _Sso({this.finishError});

  final String? finishError;

  @override
  Future<SsoAvailability> availability(ServerConfig serverConfig) async =>
      const SsoAvailability(enabled: true, buttonText: 'Login with Authentik');

  @override
  Future<SsoAttempt> start(ServerConfig serverConfig) async => SsoAttempt(
    serverConfig: serverConfig,
    authorizeUrl: Uri.parse('https://auth.example.com/authorize'),
    state: 'state',
    codeVerifier: 'verifier',
  );

  @override
  Future<AuthenticatedSession> finish(SsoAttempt attempt, Uri callback) async {
    if (finishError case final message?) throw AppException(message);
    return AuthenticatedSession(
      serverConfig: attempt.serverConfig,
      accessToken: 'created-key',
      user: demoSession().user,
      authMethod: ImmichAuthMethod.apiKey,
    );
  }
}
