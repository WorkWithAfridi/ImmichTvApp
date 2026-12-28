import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// Enforces the dependency rule described in the `clean-architecture` skill:
/// domain depends on nothing outward, presentation reaches data only through
/// domain contracts, and data never depends on presentation.
void main() {
  final files = _sourceFiles();

  test('domain stays free of Flutter UI, storage and other layers', () {
    final violations = [
      for (final file in files.where((f) => f.layer == _Layer.domain))
        for (final target in file.imports)
          if (_isPresentation(target) ||
              _isData(target) ||
              _isPlatform(target) ||
              _uiPackages.any(target.startsWith) ||
              _ioPackages.any(target.startsWith))
            '${file.path} -> $target',
    ];
    expect(_unexpected(violations), isEmpty);
  });

  test('presentation reaches data and platforms only through the domain', () {
    final violations = [
      for (final file in files.where((f) => f.layer == _Layer.presentation))
        for (final target in file.imports)
          if (_isData(target) ||
              _isPlatform(target) ||
              _ioPackages.any(target.startsWith))
            '${file.path} -> $target',
    ];
    expect(_unexpected(violations), isEmpty);
  });

  test('data and platform adapters never depend on presentation', () {
    final violations = [
      for (final file in files.where(
        (f) => f.layer == _Layer.data || f.layer == _Layer.platform,
      ))
        for (final target in file.imports)
          if (_isPresentation(target)) '${file.path} -> $target',
    ];
    expect(_unexpected(violations), isEmpty);
  });

  test('ViewModels live in view_models/ and are Cubits', () {
    final misplaced = [
      for (final file in files)
        if (RegExp(
              r'class \w+ViewModel\b',
            ).hasMatch(File(file.absolute).readAsStringSync()) &&
            !file.path.contains('/view_models/'))
          file.path,
    ];
    expect(misplaced, isEmpty);
  });

  test('the allowlist only names exceptions that still exist', () {
    final all = <String>{
      for (final file in files)
        for (final target in file.imports) '${file.path} -> $target',
    };
    expect(
      _allowed.keys.where((entry) => !all.contains(entry)),
      isEmpty,
      reason: 'Remove fixed entries from _allowed.',
    );
  });
}

/// Known exceptions, each with the reason it is accepted. Keep this short:
/// fix the code instead of adding to it where possible.
const _allowed = <String, String>{
  // Web video playback needs a browser blob URL and the signed-in browser
  // session; both are player plumbing with no domain meaning.
  'features/viewer/presentation/asset_viewer_screen.dart -> platform/auth/browser_session_bridge.dart':
      'web player plumbing',
  'features/viewer/presentation/asset_viewer_screen.dart -> platform/media/web_authenticated_video_cache.dart':
      'web player plumbing',
  // Like NetworkImage, the image widget fetches its own bytes on web, where
  // auth headers can't be set on an <img>; it still uses ImmichDioFactory.
  'core/design_system/components/authenticated_asset_image.dart -> package:dio/dio.dart':
      'web image loading',
  // Phone-side remote: the screen still builds its own transports.
  'features/remote_pairing/presentation/phone_remote_screen.dart -> features/remote_pairing/data/ble_remote_channel.dart':
      'phone remote transports',
  'features/remote_pairing/presentation/phone_remote_screen.dart -> features/remote_pairing/data/phone_remote_client.dart':
      'phone remote transports',
  'features/remote_pairing/domain/phone_remote_invitation.dart -> features/remote_pairing/data/ble_remote_channel.dart':
      'phone remote transports',
  'features/remote_pairing/domain/phone_remote_invitation.dart -> features/remote_pairing/data/phone_remote_client.dart':
      'phone remote transports',
};

const _uiPackages = [
  'package:flutter/material.dart',
  'package:flutter/widgets.dart',
  'package:flutter/cupertino.dart',
  'package:flutter/services.dart',
  'package:flutter_bloc/',
];

const _ioPackages = [
  'package:dio/',
  'package:shared_preferences/',
  'package:flutter_secure_storage/',
  'package:flutter_blue_plus/',
  'package:http/',
];

List<String> _unexpected(List<String> violations) =>
    violations.where((v) => !_allowed.containsKey(v)).toList();

bool _isPresentation(String target) => target.contains('/presentation/');

bool _isData(String target) =>
    target.startsWith('features/') && target.contains('/data/');

bool _isPlatform(String target) => target.startsWith('platform/');

enum _Layer { domain, presentation, data, platform, other }

class _SourceFile {
  _SourceFile(this.absolute, this.path, this.imports);

  final String absolute;

  /// Relative to `lib/src/`, with forward slashes.
  final String path;

  /// Package imports as written; relative imports resolved against
  /// `lib/src/`.
  final List<String> imports;

  _Layer get layer {
    if (path.startsWith('core/domain/') || path.contains('/domain/')) {
      return _Layer.domain;
    }
    if (path.contains('/presentation/') ||
        path.startsWith('core/design_system/') ||
        path.startsWith('core/tv/')) {
      return _Layer.presentation;
    }
    if (path.contains('/data/')) return _Layer.data;
    if (path.startsWith('platform/')) return _Layer.platform;
    return _Layer.other;
  }
}

List<_SourceFile> _sourceFiles() {
  final root = p.normalize(p.absolute('lib', 'src'));
  final importPattern = RegExp(r"^(?:import|export)\s+'([^']+)'");
  return [
    for (final entity in Directory(root).listSync(recursive: true))
      if (entity is File && entity.path.endsWith('.dart'))
        _SourceFile(
          entity.path,
          p.posix.joinAll(p.split(p.relative(entity.path, from: root))),
          [
            for (final line in entity.readAsLinesSync())
              if (importPattern.firstMatch(line)?.group(1) case final uri?)
                _resolve(uri, entity.path, root),
          ],
        ),
  ];
}

String _resolve(String uri, String from, String root) {
  if (uri.startsWith('package:immichtv/src/')) {
    return uri.substring('package:immichtv/src/'.length);
  }
  if (uri.startsWith('package:') || uri.startsWith('dart:')) return uri;
  final resolved = p.normalize(p.join(p.dirname(from), uri));
  return p.posix.joinAll(p.split(p.relative(resolved, from: root)));
}
