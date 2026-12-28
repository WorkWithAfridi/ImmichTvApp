import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:immichtv/src/core/domain/entities/authenticated_session.dart';
import 'package:immichtv/src/core/domain/entities/immich_auth_method.dart';
import 'package:immichtv/src/core/domain/entities/saved_profile.dart';
import 'package:immichtv/src/core/domain/entities/server_config.dart';
import 'package:immichtv/src/core/domain/entities/user_profile.dart';
import 'package:immichtv/src/core/domain/repositories/auth_repository.dart';
import 'package:immichtv/src/core/domain/repositories/sso_repository.dart';
import 'package:immichtv/src/core/errors/app_exception.dart';
import 'package:immichtv/src/features/auth/data/immich_sso_repository.dart';

const _api = 'https://photos.example.com/api';

final _server = ServerConfig(
  rawInput: 'https://photos.example.com',
  serverUrl: Uri.parse('https://photos.example.com'),
  apiUrl: Uri.parse(_api),
);

void main() {
  group('availability', () {
    test('reports the server label when OAuth is on', () async {
      final adapter = _Adapter({
        'GET $_api/server/features': _json({'oauth': true}),
        'GET $_api/server/config': _json({
          'oauthButtonText': 'Login with Authentik',
        }),
      });
      final sso = await _repository(adapter).availability(_server);

      expect(sso.enabled, isTrue);
      expect(sso.label, 'Login with Authentik');
    });

    test('is off when the server has no OAuth or cannot be read', () async {
      final off = _Adapter({
        'GET $_api/server/features': _json({'oauth': false}),
      });
      expect((await _repository(off).availability(_server)).enabled, isFalse);

      final broken = _Adapter({});
      expect(
        (await _repository(broken).availability(_server)).enabled,
        isFalse,
      );
    });

    test('falls back to a generic label', () async {
      final adapter = _Adapter({
        'GET $_api/server/features': _json({'oauth': true}),
        'GET $_api/server/config': _json({'oauthButtonText': ''}),
      });
      final sso = await _repository(adapter).availability(_server);

      expect(sso.label, 'Sign in with SSO');
    });
  });

  test('start sends the app redirect, a state and a PKCE challenge', () async {
    final adapter = _Adapter({
      'POST $_api/oauth/authorize': _json({
        'url': 'https://auth.example.com/authorize?client_id=immich',
      }),
    });
    final attempt = await _repository(adapter).start(_server);

    final body = adapter.bodies.single as Map;
    expect(body['redirectUri'], 'app.immich:///oauth-callback');
    expect(body['state'], attempt.state);
    final digest = await Sha256().hash(ascii.encode(attempt.codeVerifier));
    expect(
      body['codeChallenge'],
      base64Url.encode(digest.bytes).replaceAll('=', ''),
    );
    expect(attempt.codeVerifier.length, greaterThanOrEqualTo(43));
    expect(attempt.authorizeUrl.host, 'auth.example.com');
    expect(attempt.toString(), isNot(contains(attempt.codeVerifier)));
  });

  test('start explains a server without OAuth', () async {
    final adapter = _Adapter({
      'POST $_api/oauth/authorize': _json({'message': 'disabled'}, 400),
    });

    await expectLater(
      _repository(adapter).start(_server),
      throwsA(
        isA<AppException>().having((e) => e.code, 'code', 'sso_disabled'),
      ),
    );
  });

  group('finish', () {
    final callback = Uri.parse(
      'app.immich:///oauth-callback?code=abc&state=s1',
    );

    test(
      'trades the code for a read-only API key and signs the session out',
      () async {
        final auth = _Auth();
        final adapter = _Adapter({
          'POST $_api/oauth/callback': _json({'accessToken': 'session'}),
          'POST $_api/api-keys': _json({
            'secret': 'new-key',
            'apiKey': {'id': 'key-1'},
          }, 201),
          'POST $_api/auth/logout': _json({'successful': true}),
        });

        final session = await _repository(
          adapter,
          auth: auth,
        ).finish(_attempt(), callback);

        expect(session.accessToken, 'new-key');
        expect(session.authMethod, ImmichAuthMethod.apiKey);
        expect(auth.apiKeys, ['new-key']);
        expect(adapter.requests, [
          'POST $_api/oauth/callback',
          'POST $_api/api-keys',
          'POST $_api/auth/logout',
        ]);
        final callbackBody = adapter.bodies[0] as Map;
        expect(callbackBody['url'], callback.toString());
        expect(callbackBody['state'], 's1');
        expect(callbackBody['codeVerifier'], 'verifier');
        final keyBody = adapter.bodies[1] as Map;
        expect(keyBody['name'], 'Immich TV');
        expect(
          keyBody['permissions'],
          unorderedEquals(ImmichSsoRepository.apiKeyPermissions),
        );
        expect(
          keyBody['permissions'],
          everyElement(
            anyOf(endsWith('.read'), 'asset.view', 'asset.download'),
          ),
        );
        // The session token, never the new key, authorises key creation and
        // sign-out.
        expect(adapter.authorizations.sublist(1), [
          'Bearer session',
          'Bearer session',
        ]);
      },
    );

    test('deletes the key when it does not sign in', () async {
      final adapter = _Adapter({
        'POST $_api/oauth/callback': _json({'accessToken': 'session'}),
        'POST $_api/api-keys': _json({
          'secret': 'new-key',
          'apiKey': {'id': 'key-1'},
        }, 201),
        'DELETE $_api/api-keys/key-1': _json({}),
        'POST $_api/auth/logout': _json({}),
      });

      await expectLater(
        _repository(
          adapter,
          auth: _Auth(fails: true),
        ).finish(_attempt(), callback),
        throwsA(isA<AppException>()),
      );
      expect(adapter.requests, contains('DELETE $_api/api-keys/key-1'));
      expect(adapter.requests.last, 'POST $_api/auth/logout');
    });

    test('reports a cancelled provider page without calling Immich', () async {
      final adapter = _Adapter({});

      await expectLater(
        _repository(adapter).finish(
          _attempt(),
          Uri.parse('app.immich:///oauth-callback?error=access_denied'),
        ),
        throwsA(
          isA<AppException>().having(
            (e) => e.message,
            'message',
            'Sign-in was cancelled.',
          ),
        ),
      );
      expect(adapter.requests, isEmpty);
    });

    test('explains a rejected callback', () async {
      final adapter = _Adapter({
        'POST $_api/oauth/callback': _json({'message': 'bad'}, 401),
      });

      await expectLater(
        _repository(adapter).finish(_attempt(), callback),
        throwsA(
          isA<AppException>().having(
            (e) => e.message,
            'message',
            contains('app.immich:///oauth-callback'),
          ),
        ),
      );
    });

    test('explains a server that cannot make API keys', () async {
      final adapter = _Adapter({
        'POST $_api/oauth/callback': _json({'accessToken': 'session'}),
        'POST $_api/api-keys': _json({'message': 'no'}, 403),
        'POST $_api/auth/logout': _json({}),
      });

      await expectLater(
        _repository(adapter).finish(_attempt(), callback),
        throwsA(isA<AppException>()),
      );
      expect(adapter.requests.last, 'POST $_api/auth/logout');
    });
  });

  group('isCallback', () {
    final attempt = _attempt();

    test('matches the app redirect and the mobile-redirect endpoint', () {
      expect(
        attempt.isCallback(Uri.parse('app.immich:///oauth-callback?code=1')),
        isTrue,
      );
      expect(
        attempt.isCallback(
          Uri.parse(
            'https://public.example.com/api/oauth/mobile-redirect?code=1',
          ),
        ),
        isTrue,
      );
    });

    test('ignores the provider and Immich pages', () {
      expect(
        attempt.isCallback(Uri.parse('https://auth.example.com/login?code=1')),
        isFalse,
      );
      expect(
        attempt.isCallback(
          Uri.parse('https://photos.example.com/api/oauth/mobile-redirect'),
        ),
        isFalse,
      );
    });
  });
}

ImmichSsoRepository _repository(_Adapter adapter, {AuthRepository? auth}) =>
    ImmichSsoRepository(
      dio: Dio()..httpClientAdapter = adapter,
      authRepository: auth ?? _Auth(),
      random: Random(1),
    );

SsoAttempt _attempt() => SsoAttempt(
  serverConfig: _server,
  authorizeUrl: Uri.parse('https://auth.example.com/authorize'),
  state: 's1',
  codeVerifier: 'verifier',
);

ResponseBody _json(Object body, [int status = 200]) => ResponseBody.fromString(
  jsonEncode(body),
  status,
  headers: {
    Headers.contentTypeHeader: ['application/json'],
  },
);

class _Adapter implements HttpClientAdapter {
  _Adapter(this.responses);

  final Map<String, ResponseBody> responses;
  final requests = <String>[];
  final bodies = <Object?>[];
  final authorizations = <Object?>[];

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final key = '${options.method} ${options.uri}';
    requests.add(key);
    bodies.add(options.data);
    authorizations.add(options.headers['Authorization']);
    final response = responses[key];
    if (response == null) throw StateError('No stubbed response for $key');
    return response;
  }
}

class _Auth implements AuthRepository {
  _Auth({this.fails = false});

  final bool fails;
  final apiKeys = <String>[];

  @override
  Future<AuthenticatedSession> signInWithApiKey({
    required ServerConfig serverConfig,
    required String apiKey,
  }) async {
    apiKeys.add(apiKey);
    if (fails) throw const AppException('Key rejected.');
    return AuthenticatedSession(
      serverConfig: serverConfig,
      accessToken: apiKey,
      authMethod: ImmichAuthMethod.apiKey,
      user: const UserProfile(id: 'u', email: 'u@example.com', name: 'U'),
    );
  }

  @override
  Future<List<SavedProfile>> getSavedProfiles() async => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
