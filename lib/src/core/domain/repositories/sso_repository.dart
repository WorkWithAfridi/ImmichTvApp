import '../entities/authenticated_session.dart';
import '../entities/server_config.dart';

/// Whether a server offers single sign-on (OAuth), and what it calls it.
class SsoAvailability {
  const SsoAvailability({required this.enabled, this.buttonText});

  static const unavailable = SsoAvailability(enabled: false);

  final bool enabled;

  /// The server's own label, such as "Sign in with Authentik".
  final String? buttonText;

  String get label {
    final text = buttonText?.trim();
    return text == null || text.isEmpty ? 'Sign in with SSO' : text;
  }
}

/// One OAuth sign-in in progress: the identity provider's page to open, and
/// the values that prove the returning code belongs to this attempt. The
/// PKCE verifier and state stay in memory and are never logged.
class SsoAttempt {
  const SsoAttempt({
    required this.serverConfig,
    required this.authorizeUrl,
    required this.state,
    required this.codeVerifier,
  });

  /// The redirect Immich's own mobile app registers with identity providers.
  /// Reusing it means a server already set up for the mobile app needs no
  /// changes.
  static const redirectUri = 'app.immich:///oauth-callback';

  final ServerConfig serverConfig;
  final Uri authorizeUrl;
  final String state;
  final String codeVerifier;

  /// Whether a page the sign-in browser is about to open is the provider
  /// handing back the code: either the app redirect itself, or Immich's
  /// `mobile-redirect` endpoint, which servers with the mobile redirect
  /// override use in its place (possibly under a public address that differs
  /// from the one the TV uses).
  bool isCallback(Uri uri) {
    if (uri.scheme == 'app.immich') return true;
    final params = uri.queryParameters;
    return (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.path.endsWith('/api/oauth/mobile-redirect') &&
        (params.containsKey('code') || params.containsKey('error'));
  }

  @override
  String toString() => 'SsoAttempt(${serverConfig.serverUrl})';
}

/// Signs in through the server's identity provider. The result is a session
/// backed by a new read-only API key, so the saved profile works like any
/// other API-key profile.
abstract interface class SsoRepository {
  Future<SsoAvailability> availability(ServerConfig serverConfig);

  Future<SsoAttempt> start(ServerConfig serverConfig);

  /// Exchanges the code in [callback] for a session, creates the profile's
  /// API key with it, then ends that temporary session.
  Future<AuthenticatedSession> finish(SsoAttempt attempt, Uri callback);
}

/// For builds and platforms without a sign-in browser.
class UnavailableSsoRepository implements SsoRepository {
  const UnavailableSsoRepository();

  @override
  Future<SsoAvailability> availability(ServerConfig serverConfig) async =>
      SsoAvailability.unavailable;

  @override
  Future<SsoAttempt> start(ServerConfig serverConfig) =>
      throw UnsupportedError('SSO sign-in is not available here.');

  @override
  Future<AuthenticatedSession> finish(SsoAttempt attempt, Uri callback) =>
      throw UnsupportedError('SSO sign-in is not available here.');
}
