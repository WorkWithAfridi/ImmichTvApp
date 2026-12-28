import 'package:flutter_test/flutter_test.dart';
import 'package:immichtv/src/core/domain/entities/server_config.dart';
import 'package:immichtv/src/core/services/server_url_normalizer.dart';

void main() {
  const normalizer = ServerUrlNormalizer();

  test('a public host without a scheme tries https first, then http', () {
    final config = normalizer.normalize('photos.example.com');

    expect(config.serverUrl.toString(), 'https://photos.example.com');
    expect(config.apiUrl.toString(), 'https://photos.example.com/api');
    expect(
      normalizer.candidates('photos.example.com').map((c) => '${c.apiUrl}'),
      ['https://photos.example.com/api', 'http://photos.example.com/api'],
    );
  });

  test('a local IP without a port tries http, port 2283, then https', () {
    expect(
      normalizer.candidates('192.168.1.20').map((c) => '${c.apiUrl}'),
      [
        'http://192.168.1.20/api',
        'http://192.168.1.20:2283/api',
        'https://192.168.1.20/api',
      ],
    );
  });

  test('home-network names count as local', () {
    for (final host in ['nas', 'nas.local', 'photos.lan', 'box.home.arpa']) {
      expect(
        normalizer.normalize(host).serverUrl.scheme,
        'http',
        reason: host,
      );
    }
    expect(normalizer.normalize('10.0.0.5:2283').apiUrl.toString(),
        'http://10.0.0.5:2283/api');
  });

  test('an explicit scheme and port are kept as typed', () {
    expect(
      normalizer
          .candidates('https://photos.example.com:8443')
          .map((c) => '${c.apiUrl}'),
      ['https://photos.example.com:8443/api'],
    );
  });

  test('a pasted Immich page URL is cut back to the server', () {
    final candidates = normalizer
        .candidates('https://photos.example.com/auth/login')
        .map((c) => '${c.serverUrl}')
        .toList();
    expect(candidates, contains('https://photos.example.com'));
    final subpath = normalizer
        .candidates('https://example.com/immich/photos/abc')
        .map((c) => '${c.serverUrl}')
        .toList();
    expect(subpath, contains('https://example.com/immich'));
  });

  test('spaces typed or pasted into the address are ignored', () {
    expect(
      normalizer.normalize(' https://photos. example.com ').apiUrl.toString(),
      'https://photos.example.com/api',
    );
  });

  test('other schemes are refused', () {
    expect(() => normalizer.normalize('ftp://nas'), throwsA(isA<Exception>()));
    expect(() => normalizer.normalize('   '), throwsA(isA<Exception>()));
  });

  test('keeps an explicit api endpoint when provided', () {
    final config = normalizer.normalize('https://photos.example.com/api/');

    expect(config.serverUrl.toString(), 'https://photos.example.com');
    expect(config.apiUrl.toString(), 'https://photos.example.com/api');
  });

  test('preserves subpaths for reverse proxy installations', () {
    final config = normalizer.normalize('https://example.com/immich');

    expect(config.serverUrl.toString(), 'https://example.com/immich');
    expect(config.apiUrl.toString(), 'https://example.com/immich/api');
  });

  test('appends API endpoints without dropping the api prefix', () {
    final config = ServerConfig(
      rawInput: 'http://192.168.0.243:2283',
      serverUrl: Uri(scheme: 'http', host: '192.168.0.243', port: 2283),
      apiUrl: Uri(
        scheme: 'http',
        host: '192.168.0.243',
        port: 2283,
        path: '/api',
      ),
    );

    expect(
      config.apiEndpoint('auth/login').toString(),
      'http://192.168.0.243:2283/api/auth/login',
    );
    expect(
      config.apiEndpoint('users/me').toString(),
      'http://192.168.0.243:2283/api/users/me',
    );
  });
}
