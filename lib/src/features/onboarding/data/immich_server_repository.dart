import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../../core/config/demo_mode.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/domain/entities/server_config.dart';
import '../../../core/domain/entities/server_validation_result.dart';
import '../../../core/domain/repositories/server_repository.dart';
import '../../../core/services/server_url_normalizer.dart';

/// Finds the Immich server behind what the user typed.
///
/// Every address [ServerUrlNormalizer.candidates] suggests is probed at once;
/// the first one in priority order whose ping answers `pong` wins. The
/// address the ping finally landed on (after any HTTP → HTTPS or proxy
/// redirects) is the one kept, because sign-in is a POST and POSTs do not
/// follow redirects.
class ImmichServerRepository implements ServerRepository {
  ImmichServerRepository({
    required Dio dio,
    required ServerUrlNormalizer normalizer,
  }) : _dio = dio,
       _normalizer = normalizer;

  final Dio _dio;
  final ServerUrlNormalizer _normalizer;

  static const _pingPaths = ['server/ping', 'server-info/ping'];

  @override
  Future<ServerValidationResult> validateServer(String rawInput) async {
    final candidates = _normalizer.candidates(rawInput);
    if (DemoMode.matchesRawInput(rawInput)) {
      return ServerValidationResult(
        serverConfig: candidates.first,
        pingPath: 'demo/ping',
      );
    }

    // Started together so a dead first guess costs one timeout, not several.
    final probes = [
      for (var i = 0; i < candidates.length; i++)
        _probe(candidates[i], retry: i == 0),
    ];
    final failures = <_ProbeFailure>[];
    for (final probe in probes) {
      final result = await probe;
      if (result is ServerValidationResult) {
        // Later probes keep running; their results are simply ignored.
        for (final other in probes) {
          other.ignore();
        }
        return result;
      }
      failures.add(result as _ProbeFailure);
    }
    throw _bestError(failures, candidates.first.serverUrl);
  }

  /// A [ServerValidationResult], or a [_ProbeFailure] saying why not.
  Future<Object> _probe(ServerConfig config, {required bool retry}) async {
    final apiUrls = <Uri>[
      config.apiUrl,
      ...?await _discoveredApiUrl(config, retry: retry),
    ];
    _ProbeFailure? failure;
    for (final apiUrl in apiUrls.toSet()) {
      final candidate = config.copyWith(apiUrl: apiUrl);
      for (final pingPath in _pingPaths) {
        final outcome = await _ping(candidate, pingPath, retry: retry);
        if (outcome is ServerValidationResult) return outcome;
        final next = outcome as _ProbeFailure;
        if (next.kind == _FailureKind.notFound) {
          failure ??= next;
          continue;
        }
        // Unreachable, bad certificate or a non-Immich answer: the other
        // ping path will not do better on this address.
        failure = next;
        break;
      }
    }
    return failure ?? const _ProbeFailure(_FailureKind.notFound);
  }

  /// The API address `.well-known/immich` names, when it differs from the
  /// default. Immich itself always answers `/api`, which is resolved against
  /// the server path (not the host root) so subpath proxies keep working.
  Future<List<Uri>?> _discoveredApiUrl(
    ServerConfig config, {
    required bool retry,
  }) async {
    try {
      final response = await _dio.get<Object?>(
        config.serverEndpoint('.well-known/immich').toString(),
        options: _options(retry),
      );
      final body = response.data;
      final api = body is Map ? body['api'] : null;
      final endpoint = api is Map ? api['endpoint'] : null;
      if (endpoint is! String || endpoint.trim().isEmpty) return null;
      final trimmed = endpoint.trim();
      final absolute = Uri.tryParse(trimmed);
      if (absolute != null && absolute.hasScheme) {
        return [_stripTrailingSlash(absolute)];
      }
      final relative = trimmed.split('/').where((s) => s.isNotEmpty);
      final base = config.serverUrl.pathSegments.where((s) => s.isNotEmpty);
      return [
        config.serverUrl.replace(pathSegments: [...base, ...relative]),
      ];
    } on DioException {
      return null;
    }
  }

  Future<Object> _ping(
    ServerConfig config,
    String pingPath, {
    required bool retry,
  }) async {
    final url = config.apiEndpoint(pingPath);
    try {
      final response = await _dio.get<Object?>(
        url.toString(),
        options: _options(retry),
      );
      if (!_isPong(response.data)) {
        return _ProbeFailure(
          _FailureKind.notImmich,
          landedOn: response.realUri,
        );
      }
      return ServerValidationResult(
        serverConfig: _followRedirect(config, url, response.realUri, pingPath),
        pingPath: pingPath,
      );
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      if (status == 404) return const _ProbeFailure(_FailureKind.notFound);
      if (error.type == DioExceptionType.badCertificate ||
          _looksLikeCertificateError(error)) {
        return const _ProbeFailure(_FailureKind.badCertificate);
      }
      if (error.type == DioExceptionType.connectionError ||
          error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.receiveTimeout ||
          error.type == DioExceptionType.sendTimeout ||
          (error.type == DioExceptionType.unknown && status == null)) {
        return const _ProbeFailure(_FailureKind.unreachable);
      }
      return _ProbeFailure(
        _FailureKind.notImmich,
        landedOn: error.response?.realUri,
      );
    }
  }

  Options _options(bool retry) => Options(
    extra: {if (!retry) 'skipRetry': true},
    // Immich answers JSON; a proxy's HTML page must not throw a parse error.
    responseType: ResponseType.json,
  );

  /// Immich answers `{"res": "pong"}`.
  bool _isPong(Object? data) {
    if (data is Map) return data['res'] == 'pong';
    if (data is String) return data.contains('pong');
    return false;
  }

  /// The config for where the ping actually landed, if it was redirected
  /// (for example `http://` → `https://`, or onto another host or path).
  ServerConfig _followRedirect(
    ServerConfig config,
    Uri requested,
    Uri landed,
    String pingPath,
  ) {
    if (landed == requested || !landed.hasScheme) return config;
    final pingSegments = pingPath.split('/');
    final segments = landed.pathSegments.where((s) => s.isNotEmpty).toList();
    final endsWithPing =
        segments.length >= pingSegments.length &&
        listEquals(
          segments.sublist(segments.length - pingSegments.length),
          pingSegments,
        );
    if (!endsWithPing) return config;
    final apiSegments = segments.sublist(
      0,
      segments.length - pingSegments.length,
    );
    final origin = Uri(
      scheme: landed.scheme,
      host: landed.host,
      port: landed.hasPort ? landed.port : null,
    );
    final apiUrl = apiSegments.isEmpty
        ? origin
        : origin.replace(pathSegments: apiSegments);
    final serverSegments = apiSegments.isNotEmpty && apiSegments.last == 'api'
        ? apiSegments.sublist(0, apiSegments.length - 1)
        : apiSegments;
    final serverUrl = serverSegments.isEmpty
        ? origin
        : origin.replace(pathSegments: serverSegments);
    return config.copyWith(serverUrl: serverUrl, apiUrl: apiUrl);
  }

  bool _looksLikeCertificateError(DioException error) {
    final text = '${error.error} ${error.message}'.toLowerCase();
    return text.contains('certificate') || text.contains('handshake');
  }

  /// The most useful message across all the addresses tried: something that
  /// answered beats a certificate problem, which beats silence.
  AppException _bestError(List<_ProbeFailure> failures, Uri typed) {
    _ProbeFailure? find(_FailureKind kind) =>
        failures.where((f) => f.kind == kind).firstOrNull;

    final notImmich = find(_FailureKind.notImmich);
    if (notImmich != null) {
      final landed = notImmich.landedOn;
      final elsewhere = landed != null && landed.host != typed.host;
      return AppException(
        elsewhere
            ? 'That address sent us to ${landed.host} instead of Immich. If '
                  'the server is behind a sign-in page (such as Cloudflare '
                  'Access or Authelia), allow the Immich app through it, or '
                  'use its local address.'
            : 'That server responded, but it does not look like Immich. Check '
                  'the address, including any port such as :2283.',
        code: 'server_validation_failed',
      );
    }
    if (find(_FailureKind.badCertificate) != null) {
      return const AppException(
        'The server\'s HTTPS certificate is not trusted by this TV (for '
        'example a self-signed certificate). Use a trusted certificate, or '
        'the local address with http://, such as http://192.168.1.20:2283.',
        code: 'server_bad_certificate',
      );
    }
    if (find(_FailureKind.notFound) != null) {
      return const AppException(
        'We reached the host, but could not find Immich there. If Immich '
        'runs on a port, add it, such as :2283.',
        code: 'immich_api_not_found',
      );
    }
    return AppException(_unreachableMessage(typed), code: 'server_unreachable');
  }

  Uri _stripTrailingSlash(Uri uri) {
    final normalizedPath = uri.path.replaceFirst(RegExp(r'/+$'), '');
    return uri.replace(path: normalizedPath.isEmpty ? '' : normalizedPath);
  }

  String _unreachableMessage(Uri serverUrl) {
    if (!kIsWeb) {
      return 'We could not reach that server. Check the address, that the TV '
          'is on the same network for a local server, and that Immich is '
          'running.';
    }

    final schemeHint = serverUrl.scheme == 'http'
        ? ' If this app is loaded over HTTPS, the browser may block plain HTTP local-network requests.'
        : '';

    return 'We could not reach that server from the browser. Check that Immich is running, that the server allows browser access from this app origin, and that the browser is not blocking the connection.$schemeHint';
  }
}

enum _FailureKind { unreachable, badCertificate, notFound, notImmich }

class _ProbeFailure {
  const _ProbeFailure(this.kind, {this.landedOn});

  final _FailureKind kind;

  /// Where a redirect took the request, when something other than Immich
  /// answered.
  final Uri? landedOn;
}
