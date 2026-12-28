import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:dio/dio.dart';

import '../../../core/config/demo_mode.dart';
import '../../../core/domain/entities/authenticated_session.dart';
import '../../../core/domain/entities/immich_auth_method.dart';
import '../../../core/domain/entities/server_config.dart';
import '../../../core/domain/repositories/auth_repository.dart';
import '../../../core/domain/repositories/sso_repository.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/network/immich_headers.dart';

/// OAuth sign-in against Immich's `/oauth` endpoints, the way Immich's mobile
/// app does it: the client supplies its own state and PKCE challenge, the
/// provider returns to `app.immich:///oauth-callback`, and the callback hands
/// back a session token.
///
/// That session only lives long enough to create a read-only API key named
/// [apiKeyName]; the profile is then saved as an API-key profile and the
/// session is signed out.
class ImmichSsoRepository implements SsoRepository {
  ImmichSsoRepository({
    required Dio dio,
    required AuthRepository authRepository,
    Random? random,
  }) : _dio = dio,
       _authRepository = authRepository,
       _random = random ?? Random.secure();

  static const apiKeyName = 'Immich TV';

  /// What the TV reads: the signed-in user, albums, people, memories, the
  /// timeline, the map, and photos and videos (view and download). Nothing
  /// that changes the library.
  static const apiKeyPermissions = [
    'user.read',
    'userPreference.read',
    'album.read',
    'person.read',
    'memory.read',
    'asset.read',
    'asset.view',
    'asset.download',
    'timeline.read',
    'map.read',
  ];

  final Dio _dio;
  final AuthRepository _authRepository;
  final Random _random;

  @override
  Future<SsoAvailability> availability(ServerConfig serverConfig) async {
    if (DemoMode.matchesServerUrl(serverConfig.serverUrl)) {
      return SsoAvailability.unavailable;
    }
    try {
      final features = await _getJson(serverConfig, 'server/features');
      if (features['oauth'] != true) return SsoAvailability.unavailable;
      String? buttonText;
      try {
        final config = await _getJson(serverConfig, 'server/config');
        buttonText = config['oauthButtonText'] as String?;
      } on Object {
        // The label is optional; the generic one works.
      }
      return SsoAvailability(enabled: true, buttonText: buttonText);
    } on Object {
      return SsoAvailability.unavailable;
    }
  }

  @override
  Future<SsoAttempt> start(ServerConfig serverConfig) async {
    final codeVerifier = _randomToken(32);
    final state = _randomToken(24);
    final digest = await Sha256().hash(ascii.encode(codeVerifier));
    final codeChallenge = _base64UrlNoPadding(digest.bytes);

    try {
      final response = await _dio.post<Map<String, dynamic>>(
        serverConfig.apiEndpoint('oauth/authorize').toString(),
        data: {
          'redirectUri': SsoAttempt.redirectUri,
          'state': state,
          'codeChallenge': codeChallenge,
        },
        options: Options(headers: const {'Accept': 'application/json'}),
      );
      final url = response.data?['url'];
      final authorizeUrl = url is String ? Uri.tryParse(url) : null;
      if (authorizeUrl == null || !authorizeUrl.hasScheme) {
        throw const AppException(
          'Immich did not return a sign-in page. Check that OAuth is set up '
          'on the server.',
          code: 'sso_no_authorize_url',
        );
      }
      return SsoAttempt(
        serverConfig: serverConfig,
        authorizeUrl: authorizeUrl,
        state: state,
        codeVerifier: codeVerifier,
      );
    } on DioException catch (error) {
      throw _startError(error);
    }
  }

  @override
  Future<AuthenticatedSession> finish(SsoAttempt attempt, Uri callback) async {
    final providerError = callback.queryParameters['error'];
    if (providerError != null) {
      throw AppException(
        providerError == 'access_denied'
            ? 'Sign-in was cancelled.'
            : callback.queryParameters['error_description'] ??
                  'The sign-in page reported a problem ($providerError).',
        code: 'sso_provider_error',
      );
    }

    final serverConfig = attempt.serverConfig;
    final String sessionToken;
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        serverConfig.apiEndpoint('oauth/callback').toString(),
        data: {
          'url': callback.toString(),
          'state': attempt.state,
          'codeVerifier': attempt.codeVerifier,
        },
        options: Options(headers: const {'Accept': 'application/json'}),
      );
      final token = response.data?['accessToken'];
      if (token is! String || token.isEmpty) {
        throw const AppException(
          'Immich did not finish the sign-in. Try again.',
          code: 'sso_no_session',
        );
      }
      sessionToken = token;
    } on DioException catch (error) {
      throw _callbackError(error);
    }

    final headers = ImmichHeaders.authHeaders(
      token: sessionToken,
      authMethod: ImmichAuthMethod.password,
    );
    try {
      final String apiKey;
      final Object? apiKeyId;
      try {
        final response = await _dio.post<Map<String, dynamic>>(
          serverConfig.apiEndpoint('api-keys').toString(),
          data: {'name': apiKeyName, 'permissions': apiKeyPermissions},
          options: Options(headers: headers),
        );
        final secret = response.data?['secret'];
        if (secret is! String || secret.isEmpty) {
          throw const AppException(
            'Immich did not return an API key for this TV. Try again.',
            code: 'sso_no_api_key',
          );
        }
        apiKey = secret;
        final created = response.data?['apiKey'];
        apiKeyId = created is Map ? created['id'] : response.data?['id'];
      } on DioException catch (error) {
        throw _apiKeyError(error);
      }
      try {
        return await _authRepository.signInWithApiKey(
          serverConfig: serverConfig,
          apiKey: apiKey,
        );
      } on Object {
        // Don't leave a key behind that no profile uses.
        if (apiKeyId is String) {
          await _deleteApiKey(serverConfig, apiKeyId, headers);
        }
        rethrow;
      }
    } finally {
      // The profile signs in with its API key from now on.
      await _signOut(serverConfig, headers);
    }
  }

  Future<void> _deleteApiKey(
    ServerConfig serverConfig,
    String id,
    Map<String, String> headers,
  ) async {
    try {
      await _dio.delete<void>(
        serverConfig.apiEndpoint('api-keys/$id').toString(),
        options: Options(headers: headers),
      );
    } on Object {
      // The user can still revoke it under Account settings.
    }
  }

  Future<void> _signOut(
    ServerConfig serverConfig,
    Map<String, String> headers,
  ) async {
    try {
      await _dio.post<void>(
        serverConfig.apiEndpoint('auth/logout').toString(),
        options: Options(headers: headers),
      );
    } on Object {
      // Best effort: an unused session does no harm and expires with the
      // provider's sign-out.
    }
  }

  Future<Map<String, dynamic>> _getJson(
    ServerConfig serverConfig,
    String path,
  ) async {
    final response = await _dio.get<Map<String, dynamic>>(
      serverConfig.apiEndpoint(path).toString(),
      options: Options(headers: const {'Accept': 'application/json'}),
    );
    return response.data ?? const {};
  }

  String _randomToken(int byteCount) => _base64UrlNoPadding([
    for (var i = 0; i < byteCount; i++) _random.nextInt(256),
  ]);

  static String _base64UrlNoPadding(List<int> bytes) =>
      base64Url.encode(bytes).replaceAll('=', '');

  static AppException _startError(DioException error) {
    final status = error.response?.statusCode;
    if (status == 400 || status == 404) {
      return const AppException(
        "This server hasn't turned on SSO sign-in. Sign in with a password "
        'or an API key.',
        code: 'sso_disabled',
      );
    }
    return const AppException(
      "Couldn't reach Immich to start the sign-in. Check the connection and "
      'try again.',
      code: 'sso_start_failed',
    );
  }

  static AppException _callbackError(DioException error) {
    final status = error.response?.statusCode;
    if (status == 400 || status == 401) {
      return const AppException(
        "Immich didn't accept the sign-in. If it keeps happening, ask your "
        'server admin to allow app.immich:///oauth-callback as a redirect '
        'URI, the same one the Immich mobile app uses.',
        code: 'sso_callback_rejected',
      );
    }
    return const AppException(
      "Couldn't finish the sign-in. Check the connection and try again.",
      code: 'sso_callback_failed',
    );
  }

  static AppException _apiKeyError(DioException error) {
    final status = error.response?.statusCode;
    if (status == 400) {
      return const AppException(
        'This Immich server is too old to create the read-only key Immich TV '
        'uses for SSO. Create an API key in Immich and sign in with it.',
        code: 'sso_api_key_unsupported',
      );
    }
    if (status == 403) {
      return const AppException(
        "Signed in, but this account can't create API keys. Ask your server "
        'admin, or sign in with an existing API key.',
        code: 'sso_api_key_forbidden',
      );
    }
    return const AppException(
      "Signed in, but couldn't create this TV's API key. Try again.",
      code: 'sso_api_key_failed',
    );
  }
}
