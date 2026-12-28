import '../errors/app_exception.dart';
import '../domain/entities/server_config.dart';

/// Turns what a user typed into the Immich addresses worth trying.
///
/// People type `photos.example.com`, `192.168.1.20`, `nas.local:2283`,
/// `https://example.com/immich`, or paste a page URL from their browser such
/// as `https://photos.example.com/auth/login`. [candidates] lists the
/// plausible server addresses for that input, most likely first, so the
/// server check can try them and keep the one that answers as Immich.
class ServerUrlNormalizer {
  const ServerUrlNormalizer();

  /// Immich's default port, tried for local hosts typed without a port.
  static const immichPort = 2283;

  /// First path segments of Immich web pages. A pasted page URL is cut at
  /// the first of these to find the server address.
  static const _webRoutes = {
    'auth',
    'photos',
    'albums',
    'people',
    'explore',
    'sharing',
    'search',
    'map',
    'user-settings',
    'admin',
    'favorites',
    'archive',
    'trash',
    'memory',
    'places',
    'folders',
    'tags',
    'partners',
    'utilities',
    'buy',
    'shared-links',
    'share',
    'link-expired',
    'locked',
  };

  /// The most likely address for [rawInput].
  ServerConfig normalize(String rawInput) => candidates(rawInput).first;

  /// Addresses to try for [rawInput], most likely first (at most eight).
  ///
  /// * No scheme: local hosts (private IPs, `localhost`, `.local`, names
  ///   without a dot, port 2283) try `http` first, everything else `https`
  ///   first, then the other.
  /// * Local host over `http` without a port: also tries port 2283.
  /// * A pasted page URL (`/auth/login`, `/photos/…`) is cut back to the
  ///   server, and a path is also tried without it.
  /// * A path ending in `/api` is taken as the API address itself.
  List<ServerConfig> candidates(String rawInput) {
    final compact = rawInput.replaceAll(RegExp(r'\s+'), '');
    if (compact.isEmpty) {
      throw const AppException(
        'Enter the URL of your Immich server to continue.',
        code: 'empty_server_url',
      );
    }

    final schemeMatch = RegExp(
      r'^([a-zA-Z][a-zA-Z0-9+.-]*)://',
    ).firstMatch(compact);
    final typedScheme = schemeMatch?.group(1)?.toLowerCase();
    if (typedScheme != null &&
        typedScheme != 'http' &&
        typedScheme != 'https') {
      throw const AppException(
        'Use an address that starts with http:// or https://.',
        code: 'invalid_server_url',
      );
    }

    final parsed = Uri.tryParse(
      typedScheme == null ? 'http://$compact' : compact,
    );
    if (parsed == null || parsed.host.isEmpty) {
      throw const AppException(
        'That server URL does not look valid yet.',
        code: 'invalid_server_url',
      );
    }

    final host = parsed.host;
    final typedPort = parsed.hasPort ? parsed.port : null;
    final local = isLocalHost(host) || typedPort == immichPort;

    final schemes = typedScheme != null
        ? [typedScheme]
        : local
        ? ['http', 'https']
        : ['https', 'http'];

    final segments = parsed.pathSegments.where((s) => s.isNotEmpty).toList();
    final paths = <List<String>>[segments];
    final webRoute = segments.indexWhere(
      (segment) => _webRoutes.contains(segment.toLowerCase()),
    );
    if (webRoute >= 0) paths.add(segments.sublist(0, webRoute));
    if (segments.isNotEmpty) paths.add(const []);

    final configs = <ServerConfig>[];
    final seen = <String>{};
    for (final scheme in schemes) {
      final ports = <int?>[
        typedPort,
        if (typedPort == null && local && scheme == 'http') immichPort,
      ];
      for (final port in ports) {
        for (final path in paths) {
          final config = _config(rawInput, scheme, host, port, path);
          if (seen.add(config.apiUrl.toString())) configs.add(config);
        }
      }
    }
    return configs.take(8).toList(growable: false);
  }

  ServerConfig _config(
    String rawInput,
    String scheme,
    String host,
    int? port,
    List<String> path,
  ) {
    final base = Uri(scheme: scheme, host: host, port: port);
    if (path.isNotEmpty && path.last.toLowerCase() == 'api') {
      final serverPath = path.sublist(0, path.length - 1);
      return ServerConfig(
        rawInput: rawInput,
        serverUrl: _withPath(base, serverPath),
        apiUrl: _withPath(base, path),
      );
    }
    return ServerConfig(
      rawInput: rawInput,
      serverUrl: _withPath(base, path),
      apiUrl: _withPath(base, [...path, 'api']),
    );
  }

  /// [Uri.replace] with no segments still leaves a trailing `/`; keep the
  /// bare origin instead so `serverUrl` reads `https://host`.
  Uri _withPath(Uri base, List<String> path) =>
      path.isEmpty ? base : base.replace(pathSegments: path);

  /// Whether [host] is on the local network: loopback, private and
  /// link-local IPs, IPv6 literals, `localhost`, single-label names and the
  /// usual home-network suffixes.
  static bool isLocalHost(String host) {
    final h = host.toLowerCase();
    if (h == 'localhost' || h.contains(':')) return true; // IPv6 literal.
    final ip = RegExp(
      r'^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$',
    ).firstMatch(h);
    if (ip != null) {
      final a = int.parse(ip.group(1)!);
      final b = int.parse(ip.group(2)!);
      return a == 10 ||
          a == 127 ||
          (a == 172 && b >= 16 && b <= 31) ||
          (a == 192 && b == 168) ||
          (a == 169 && b == 254) ||
          (a == 100 && b >= 64 && b <= 127); // Tailscale / CGNAT.
    }
    if (!h.contains('.')) return true;
    const suffixes = [
      '.local',
      '.lan',
      '.home',
      '.internal',
      '.home.arpa',
      '.localdomain',
      '.ts.net',
    ];
    return suffixes.any(h.endsWith);
  }
}
