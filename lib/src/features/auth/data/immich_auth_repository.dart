import 'dart:convert';

import 'package:dio/dio.dart';

import '../../../core/config/demo_mode.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/domain/entities/authenticated_session.dart';
import '../../../core/domain/entities/immich_auth_method.dart';
import '../../../core/domain/entities/saved_profile.dart';
import '../../../core/domain/entities/saved_profile_secret.dart';
import '../../../core/domain/entities/server_config.dart';
import '../../../core/domain/entities/user_profile.dart';
import '../../../core/network/immich_headers.dart';
import '../../../core/domain/repositories/auth_repository.dart';
import '../../../core/domain/repositories/server_capabilities_repository.dart';
import '../../../features/mock/data/mock_auth_repository.dart';
import '../../../platform/auth/browser_session_bridge.dart';
import '../../../platform/storage/profile_storage.dart';

class ImmichAuthRepository implements AuthRepository {
  ImmichAuthRepository({
    required Dio dio,
    required ProfileStorage profileStorage,
    ServerCapabilitiesRepository? capabilitiesRepository,
  }) : _dio = dio,
       _profileStorage = profileStorage,
       _capabilitiesRepository = capabilitiesRepository;

  final Dio _dio;
  final ProfileStorage _profileStorage;
  final ServerCapabilitiesRepository? _capabilitiesRepository;

  @override
  Future<AuthenticatedSession> signIn({
    required ServerConfig serverConfig,
    required String email,
    required String password,
  }) async {
    final trimmedEmail = email.trim();
    if (trimmedEmail.isEmpty || password.isEmpty) {
      throw const AppException(
        'Enter both email and password to sign in.',
        code: 'missing_credentials',
      );
    }

    if (DemoMode.matchesServerUrl(serverConfig.serverUrl)) {
      if (!DemoMode.matchesCredentials(
        email: trimmedEmail,
        password: password,
      )) {
        throw AppException(
          'Use the demo credentials for ${DemoMode.serverUrl}.',
          code: 'invalid_demo_credentials',
        );
      }
      return MockAuthRepository(profileStorage: _profileStorage).signIn(
        serverConfig: serverConfig,
        email: trimmedEmail,
        password: password,
      );
    }

    try {
      return await _signInRemote(
        serverConfig: serverConfig,
        email: trimmedEmail,
        password: password,
      );
    } on DioException catch (error) {
      throw _mapSignInError(error);
    }
  }

  @override
  Future<AuthenticatedSession> signInWithApiKey({
    required ServerConfig serverConfig,
    required String apiKey,
  }) async {
    // Keys never contain whitespace; a key pasted from a phone or a note can
    // pick up spaces or line breaks in the middle.
    final trimmedApiKey = apiKey.replaceAll(RegExp(r'\s+'), '');
    if (trimmedApiKey.isEmpty) {
      throw const AppException(
        'Enter an API key to continue.',
        code: 'missing_api_key',
      );
    }

    if (DemoMode.matchesServerUrl(serverConfig.serverUrl)) {
      return MockAuthRepository(
        profileStorage: _profileStorage,
      ).signInWithApiKey(serverConfig: serverConfig, apiKey: trimmedApiKey);
    }

    try {
      return await _authenticateWithCredential(
        serverConfig: serverConfig,
        credential: trimmedApiKey,
        authMethod: ImmichAuthMethod.apiKey,
      );
    } on DioException catch (error) {
      throw _mapApiKeyError(error);
    }
  }

  @override
  Future<List<SavedProfile>> getSavedProfiles() {
    return _profileStorage.readProfiles();
  }

  @override
  Future<void> saveProfile({
    required AuthenticatedSession session,
    String? password,
    String? apiKey,
    String? pin,
  }) async {
    if (pin != null) {
      _validatePin(pin);
    }
    switch (session.authMethod) {
      case ImmichAuthMethod.password:
        if (password == null || password.isEmpty) {
          throw const AppException(
            'Enter both email and password to save this profile.',
            code: 'missing_credentials',
          );
        }
      case ImmichAuthMethod.apiKey:
        if (apiKey == null || apiKey.isEmpty) {
          throw const AppException(
            'Enter an API key to save this profile.',
            code: 'missing_api_key',
          );
        }
    }

    final profile = _savedProfileFromSession(session, pinEnabled: pin != null);
    await _profileStorage.saveProfile(profile);
    await _profileStorage.saveProfileSecret(
      profileId: profile.id,
      secret: SavedProfileSecret(password: password, apiKey: apiKey, pin: pin),
    );
  }

  @override
  Future<AuthenticatedSession> signInWithSavedProfile({
    required String profileId,
    String? pin,
  }) async {
    final profiles = await _profileStorage.readProfiles();
    SavedProfile? profile;
    for (final item in profiles) {
      if (item.id == profileId) {
        profile = item;
        break;
      }
    }
    if (profile == null) {
      throw const AppException(
        'That profile is no longer available on this device.',
        code: 'profile_not_found',
      );
    }

    if (DemoMode.matchesServerUrl(profile.serverConfig.serverUrl)) {
      return MockAuthRepository(
        profileStorage: _profileStorage,
      ).signInWithSavedProfile(profileId: profileId, pin: pin);
    }

    final secret = await _profileStorage.readProfileSecret(profileId);
    if (secret == null) {
      throw const AppException(
        'Saved credentials for that profile are unavailable.',
        code: 'profile_secret_missing',
      );
    }

    if (profile.pinEnabled) {
      if (pin == null) {
        throw const AppException(
          'Enter the PIN for this profile.',
          code: 'pin_required',
        );
      }
      _validatePin(pin);
      if (secret.pin != pin) {
        throw const AppException(
          'That PIN did not match this profile.',
          code: 'invalid_pin',
        );
      }
    }

    try {
      final session = switch (profile.authMethod) {
        ImmichAuthMethod.password => await _signInRemote(
          serverConfig: profile.serverConfig,
          email: profile.email,
          password: secret.password ?? '',
        ),
        ImmichAuthMethod.apiKey => await _authenticateWithCredential(
          serverConfig: profile.serverConfig,
          credential: secret.apiKey ?? '',
          authMethod: ImmichAuthMethod.apiKey,
        ),
      };
      await _profileStorage.saveProfile(
        profile.copyWith(lastUsedAt: DateTime.now()),
      );
      return session;
    } on DioException catch (error) {
      throw profile.authMethod == ImmichAuthMethod.apiKey
          ? _mapApiKeyError(error)
          : _mapSignInError(error);
    }
  }

  @override
  Future<void> setProfilePin({
    required String profileId,
    required bool enabled,
    String? pin,
  }) async {
    final profiles = await _profileStorage.readProfiles();
    SavedProfile? profile;
    for (final item in profiles) {
      if (item.id == profileId) {
        profile = item;
        break;
      }
    }
    if (profile == null) {
      throw const AppException(
        'That profile is no longer available on this device.',
        code: 'profile_not_found',
      );
    }

    final secret = await _profileStorage.readProfileSecret(profileId);
    if (secret == null) {
      throw const AppException(
        'Saved credentials for that profile are unavailable.',
        code: 'profile_secret_missing',
      );
    }

    String? nextPin;
    if (enabled) {
      if (pin == null) {
        throw const AppException(
          'Enter a 4-digit PIN to protect this profile.',
          code: 'pin_required',
        );
      }
      _validatePin(pin);
      nextPin = pin;
    }

    await _profileStorage.saveProfile(profile.copyWith(pinEnabled: enabled));
    await _profileStorage.saveProfileSecret(
      profileId: profileId,
      secret: SavedProfileSecret(
        password: secret.password,
        apiKey: secret.apiKey,
        pin: nextPin,
      ),
    );
  }

  @override
  Future<void> signOut() async {
    resetBrowserImmichSessions();
  }

  Future<AuthenticatedSession> _signInRemote({
    required ServerConfig serverConfig,
    required String email,
    required String password,
  }) async {
    Response<Map<String, dynamic>> response;
    try {
      response = await _postLogin(serverConfig, email, password);
    } on DioException catch (error) {
      // POSTs do not follow redirects. A server that moved (most often
      // http:// → https://, including profiles saved before the server check
      // kept the redirected address) answers 301/302/307/308: sign in where
      // it points instead.
      final moved = _redirectedConfig(serverConfig, error, 'auth/login');
      if (moved == null) rethrow;
      serverConfig = moved;
      response = await _postLogin(serverConfig, email, password);
    }

    final payload = response.data ?? const <String, dynamic>{};
    final token = payload['accessToken'] as String?;
    if (token == null || token.isEmpty) {
      throw const AppException(
        'Immich did not return a session token.',
        code: 'missing_access_token',
      );
    }

    final session = await _authenticateWithCredential(
      serverConfig: serverConfig,
      credential: token,
      authMethod: ImmichAuthMethod.password,
    );

    await primeBrowserImmichSession(
      serverConfig: serverConfig,
      email: email,
      password: password,
    );

    return session;
  }

  Future<Response<Map<String, dynamic>>> _postLogin(
    ServerConfig serverConfig,
    String email,
    String password,
  ) {
    return _dio.post<Map<String, dynamic>>(
      serverConfig.apiEndpoint('auth/login').toString(),
      data: {'email': email, 'password': password},
    );
  }

  /// The config a redirect response for [endpoint] points to, if any.
  ServerConfig? _redirectedConfig(
    ServerConfig config,
    DioException error,
    String endpoint,
  ) {
    final status = error.response?.statusCode;
    if (status == null || status < 300 || status >= 400) return null;
    final location = error.response?.headers.value('location');
    if (location == null || location.isEmpty) return null;
    final target = config.apiEndpoint(endpoint).resolve(location);
    final segments = target.pathSegments.where((s) => s.isNotEmpty).toList();
    final endpointSegments = endpoint.split('/');
    if (segments.length < endpointSegments.length) return null;
    final tail = segments.sublist(segments.length - endpointSegments.length);
    if (tail.join('/') != endpoint) return null;
    final apiSegments = segments.sublist(
      0,
      segments.length - endpointSegments.length,
    );
    final origin = Uri(
      scheme: target.scheme,
      host: target.host,
      port: target.hasPort ? target.port : null,
    );
    Uri at(List<String> path) =>
        path.isEmpty ? origin : origin.replace(pathSegments: path);
    final serverSegments = apiSegments.isNotEmpty && apiSegments.last == 'api'
        ? apiSegments.sublist(0, apiSegments.length - 1)
        : apiSegments;
    return config.copyWith(
      serverUrl: at(serverSegments),
      apiUrl: at(apiSegments),
    );
  }

  Future<AuthenticatedSession> _authenticateWithCredential({
    required ServerConfig serverConfig,
    required String credential,
    required ImmichAuthMethod authMethod,
  }) async {
    final options = Options(
      headers: ImmichHeaders.authHeaders(
        token: credential,
        authMethod: authMethod,
      ),
    );
    Response<Map<String, dynamic>> profileResponse;
    try {
      profileResponse = await _dio.get<Map<String, dynamic>>(
        serverConfig.apiEndpoint('users/me').toString(),
        options: options,
      );
    } on DioException catch (error) {
      final moved = _redirectedConfig(serverConfig, error, 'users/me');
      if (moved == null) rethrow;
      serverConfig = moved;
      profileResponse = await _dio.get<Map<String, dynamic>>(
        serverConfig.apiEndpoint('users/me').toString(),
        options: options,
      );
    }

    final user = UserProfile.fromJson(
      profileResponse.data ?? const <String, dynamic>{},
    );

    final session = AuthenticatedSession(
      serverConfig: serverConfig,
      accessToken: credential,
      user: user,
      authMethod: authMethod,
    );
    return _withCapabilities(session);
  }

  /// Capability discovery is best-effort: a server that does not expose the
  /// probe endpoints (or a flaky connection) simply yields unknown features.
  Future<AuthenticatedSession> _withCapabilities(
    AuthenticatedSession session,
  ) async {
    final repository = _capabilitiesRepository;
    if (repository == null ||
        DemoMode.matchesServerUrl(session.serverConfig.serverUrl)) {
      return session;
    }

    try {
      return session.copyWith(capabilities: await repository.fetch(session));
    } catch (_) {
      return session;
    }
  }

  AppException _mapSignInError(DioException error) {
    final statusCode = error.response?.statusCode;
    if (statusCode == 401) {
      return const AppException(
        'Immich rejected those credentials. Double-check your email and password.',
        code: 'invalid_credentials',
      );
    }

    return _connectionError(error) ??
        AppException(
          'We could not complete the sign-in request right now.',
          code: 'sign_in_failed',
          cause: error,
        );
  }

  /// A clearer message when the request never reached Immich.
  AppException? _connectionError(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionError:
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.sendTimeout:
        return AppException(
          'We could not reach the server. Check that the TV is online (and on '
          'the same network for a local server) and try again.',
          code: 'server_unreachable',
          cause: error,
        );
      case DioExceptionType.badCertificate:
        return AppException(
          'The server\'s HTTPS certificate is not trusted by this TV.',
          code: 'server_bad_certificate',
          cause: error,
        );
      default:
        return null;
    }
  }

  AppException _mapApiKeyError(DioException error) {
    final statusCode = error.response?.statusCode;
    if (statusCode == 403) {
      return const AppException(
        'Immich accepted this API key, but it is missing a permission the '
        'app needs. In Immich, create a key with all permissions, or with '
        'read access to your user, assets (view and download), albums, '
        'people, memories, the timeline and the map.',
        code: 'api_key_missing_permission',
      );
    }
    if (statusCode == 401) {
      return const AppException(
        'Immich rejected that API key. Check it was copied completely (keys '
        'are long and case-sensitive) and has not been deleted in Immich.',
        code: 'invalid_api_key',
      );
    }

    final unreachable = _connectionError(error);
    if (unreachable != null) return unreachable;
    return AppException(
      'We could not verify that API key right now.',
      code: 'api_key_failed',
      cause: error,
    );
  }

  SavedProfile _savedProfileFromSession(
    AuthenticatedSession session, {
    bool pinEnabled = true,
  }) {
    return SavedProfile(
      id: _profileIdForSession(session),
      name: session.user.name,
      email: session.user.email,
      serverConfig: session.serverConfig,
      lastUsedAt: DateTime.now(),
      authMethod: session.authMethod,
      pinEnabled: pinEnabled,
    );
  }

  String _profileIdForSession(AuthenticatedSession session) {
    return base64Url.encode(
      utf8.encode(
        '${session.serverConfig.serverUrl}::${session.user.id.toLowerCase()}',
      ),
    );
  }

  void _validatePin(String pin) {
    if (!RegExp(r'^\d{4}$').hasMatch(pin)) {
      throw const AppException(
        'Enter a 4-digit PIN to save or unlock a profile.',
        code: 'invalid_pin_format',
      );
    }
  }
}
