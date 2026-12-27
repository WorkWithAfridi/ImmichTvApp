import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../../core/config/demo_mode.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/domain/entities/server_config.dart';
import '../../../core/domain/entities/server_validation_result.dart';
import '../../../core/domain/repositories/server_repository.dart';
import '../../../core/services/server_url_normalizer.dart';

class ImmichServerRepository implements ServerRepository {
  ImmichServerRepository({
    required Dio dio,
    required ServerUrlNormalizer normalizer,
  }) : _dio = dio,
       _normalizer = normalizer;

  final Dio _dio;
  final ServerUrlNormalizer _normalizer;

  @override
  Future<ServerValidationResult> validateServer(String rawInput) async {
    var config = _normalizer.normalize(rawInput);
    if (DemoMode.matchesRawInput(rawInput)) {
      return ServerValidationResult(
        serverConfig: config,
        pingPath: 'demo/ping',
      );
    }
    config = await _discoverApiEndpoint(config);

    final pingPath = await _pingCompatibleEndpoint(config);
    return ServerValidationResult(serverConfig: config, pingPath: pingPath);
  }

  Future<ServerConfig> _discoverApiEndpoint(ServerConfig config) async {
    final wellKnownUrl = config.serverEndpoint('.well-known/immich');

    try {
      final response = await _dio.get<Map<String, dynamic>>(
        wellKnownUrl.toString(),
      );
      final body = response.data;
      final api = body?['api'];
      final endpoint = api is Map<String, dynamic>
          ? api['endpoint'] as String?
          : null;

      if (endpoint == null || endpoint.trim().isEmpty) {
        return config;
      }

      final resolvedApiUrl = config.serverUrl.resolve(endpoint);
      return config.copyWith(apiUrl: _stripTrailingSlash(resolvedApiUrl));
    } on DioException {
      return config;
    }
  }

  Future<String> _pingCompatibleEndpoint(ServerConfig config) async {
    final candidates = ['server/ping', 'server-info/ping'];

    for (final candidate in candidates) {
      try {
        await _dio.get<dynamic>(config.apiEndpoint(candidate).toString());
        return candidate;
      } on DioException catch (error) {
        if (error.response?.statusCode == 404) {
          continue;
        }

        if (error.type == DioExceptionType.connectionError ||
            error.type == DioExceptionType.connectionTimeout ||
            error.type == DioExceptionType.receiveTimeout) {
          throw AppException(
            _unreachableMessage(config.serverUrl),
            code: 'server_unreachable',
          );
        }

        throw const AppException(
          'That server responded, but it does not look like a compatible Immich instance yet.',
          code: 'server_validation_failed',
        );
      }
    }

    throw const AppException(
      'We reached the host, but could not find a supported Immich API endpoint.',
      code: 'immich_api_not_found',
    );
  }

  Uri _stripTrailingSlash(Uri uri) {
    final normalizedPath = uri.path.replaceFirst(RegExp(r'/+$'), '');
    return uri.replace(path: normalizedPath.isEmpty ? '' : normalizedPath);
  }

  String _unreachableMessage(Uri serverUrl) {
    if (!kIsWeb) {
      return 'We could not reach that server. Check the URL and make sure Immich is available.';
    }

    final schemeHint = serverUrl.scheme == 'http'
        ? ' If this app is loaded over HTTPS, the browser may block plain HTTP local-network requests.'
        : '';

    return 'We could not reach that server from the browser. Check that Immich is running, that the server allows browser access from this app origin, and that the browser is not blocking the connection.$schemeHint';
  }
}
