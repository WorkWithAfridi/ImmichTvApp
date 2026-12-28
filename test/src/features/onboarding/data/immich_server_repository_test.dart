import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:immichtv/src/core/errors/app_exception.dart';
import 'package:immichtv/src/core/services/server_url_normalizer.dart';
import 'package:immichtv/src/features/onboarding/data/immich_server_repository.dart';

void main() {
  ImmichServerRepository repository(Map<String, _Reply> replies) {
    final dio = Dio()..httpClientAdapter = _FakeAdapter(replies);
    return ImmichServerRepository(
      dio: dio,
      normalizer: const ServerUrlNormalizer(),
    );
  }

  test('a cloud host typed without a scheme is found over https', () async {
    final result = await repository({
      'https://photos.example.com/api/server/ping': _Reply.pong(),
    }).validateServer('photos.example.com');

    expect(
      result.serverConfig.apiUrl.toString(),
      'https://photos.example.com/api',
    );
    expect(result.pingPath, 'server/ping');
  });

  test('an http address that redirects to https keeps the https one', () async {
    final result = await repository({
      'http://photos.example.com/api/server/ping': _Reply.pong(
        redirectedTo: 'https://photos.example.com/api/server/ping',
      ),
    }).validateServer('http://photos.example.com');

    expect(
      result.serverConfig.serverUrl.toString(),
      'https://photos.example.com',
    );
    expect(
      result.serverConfig.apiUrl.toString(),
      'https://photos.example.com/api',
    );
  });

  test('a local IP without a port finds Immich on 2283', () async {
    final result = await repository({
      'http://192.168.1.20:2283/api/server/ping': _Reply.pong(),
    }).validateServer('192.168.1.20');

    expect(
      result.serverConfig.apiUrl.toString(),
      'http://192.168.1.20:2283/api',
    );
  });

  test(
    'a subpath proxy keeps its path despite .well-known saying /api',
    () async {
      final result = await repository({
        'https://example.com/immich/.well-known/immich': _Reply.json({
          'api': {'endpoint': '/api'},
        }),
        'https://example.com/immich/api/server/ping': _Reply.pong(),
      }).validateServer('https://example.com/immich');

      expect(
        result.serverConfig.apiUrl.toString(),
        'https://example.com/immich/api',
      );
    },
  );

  test('a pasted browser page URL finds the server', () async {
    final result = await repository({
      'https://photos.example.com/api/server/ping': _Reply.pong(),
    }).validateServer('https://photos.example.com/auth/login');

    expect(
      result.serverConfig.serverUrl.toString(),
      'https://photos.example.com',
    );
  });

  test('older servers answer on server-info/ping', () async {
    final result = await repository({
      'https://photos.example.com/api/server-info/ping': _Reply.pong(),
    }).validateServer('https://photos.example.com');

    expect(result.pingPath, 'server-info/ping');
  });

  test('a sign-in page in front of Immich is reported, not accepted', () async {
    final future = repository({
      'https://photos.example.com/api/server/ping': _Reply.html(
        redirectedTo: 'https://team.cloudflareaccess.com/login',
      ),
    }).validateServer('https://photos.example.com');

    await expectLater(
      future,
      throwsA(
        isA<AppException>()
            .having((e) => e.code, 'code', 'server_validation_failed')
            .having(
              (e) => e.message,
              'message',
              contains('team.cloudflareaccess.com'),
            ),
      ),
    );
  });

  test('nothing listening reports the server as unreachable', () async {
    await expectLater(
      repository({}).validateServer('192.168.1.99'),
      throwsA(
        isA<AppException>().having((e) => e.code, 'code', 'server_unreachable'),
      ),
    );
  });
}

class _Reply {
  _Reply(
    this.status,
    this.body, {
    this.contentType = 'application/json',
    this.redirectedTo,
  });

  factory _Reply.pong({String? redirectedTo}) =>
      _Reply(200, jsonEncode({'res': 'pong'}), redirectedTo: redirectedTo);

  factory _Reply.json(Object body) => _Reply(200, jsonEncode(body));

  factory _Reply.html({String? redirectedTo}) => _Reply(
    200,
    '<html><body>Sign in</body></html>',
    contentType: 'text/html',
    redirectedTo: redirectedTo,
  );

  final int status;
  final String body;
  final String contentType;
  final String? redirectedTo;
}

/// Answers known URLs; anything else is a 404 on a reachable host, except
/// hosts with no known URL at all, which refuse the connection.
class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.replies);

  final Map<String, _Reply> replies;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final url = options.uri.toString();
    final reply = replies[url];
    if (reply == null) {
      final origin = options.uri.replace(path: '').toString();
      final hostKnown = replies.keys.any((k) => k.startsWith('$origin/'));
      if (!hostKnown) {
        throw DioException.connectionError(
          requestOptions: options,
          reason: 'connection refused',
        );
      }
      return ResponseBody.fromString('Not found', 404);
    }
    final body = ResponseBody.fromString(
      reply.body,
      reply.status,
      headers: {
        Headers.contentTypeHeader: [reply.contentType],
      },
    );
    if (reply.redirectedTo != null) {
      body.redirects = [
        RedirectRecord(301, 'GET', Uri.parse(reply.redirectedTo!)),
      ];
    }
    return body;
  }
}
