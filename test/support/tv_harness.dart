import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:immichtv/src/core/domain/repositories/search_repository.dart';
import 'package:immichtv/src/core/design_system/theme/zora_theme.dart';
import 'package:immichtv/src/core/domain/entities/authenticated_session.dart';
import 'package:immichtv/src/core/domain/entities/immich_auth_method.dart';
import 'package:immichtv/src/core/domain/entities/server_config.dart';
import 'package:immichtv/src/core/domain/entities/user_profile.dart';
import 'package:immichtv/src/core/domain/repositories/asset_detail_repository.dart';
import 'package:immichtv/src/core/domain/repositories/asset_image_repository.dart';
import 'package:immichtv/src/core/domain/repositories/auth_repository.dart';
import 'package:immichtv/src/core/domain/repositories/hls_session_repository.dart';
import 'package:immichtv/src/core/domain/repositories/home_feed_repository.dart';
import 'package:immichtv/src/core/domain/repositories/media_repository.dart';
import 'package:immichtv/src/core/domain/repositories/playback_preferences.dart';
import 'package:immichtv/src/core/domain/repositories/screensaver_preferences.dart';
import 'package:immichtv/src/core/domain/repositories/system_screensaver.dart';
import 'package:immichtv/src/core/domain/repositories/voice_input.dart';
import 'package:immichtv/src/core/tv/tv_key_map.dart';
import 'package:immichtv/src/features/home/domain/home_settings.dart';
import 'package:immichtv/src/features/mock/data/mock_asset_detail_repository.dart';
import 'package:immichtv/src/features/mock/data/mock_media_repository.dart';
import 'package:immichtv/src/features/viewer/domain/hdr_playback_preference.dart';

/// Pumps [child] the way the app runs on a TV: a 960 x 540 dp window at
/// 1080p density, the ZORA theme and the remote key map at the root. With
/// [onCanvas] the window has the 1280 x 720 dp the app's `TvCanvas` gives it.
Future<void> pumpTv(
  WidgetTester tester,
  Widget child, {
  List<RepositoryProvider<Object>> providers = const [],
  bool onCanvas = false,
}) async {
  tester.view.physicalSize = const Size(1920, 1080);
  tester.view.devicePixelRatio = onCanvas ? 1.5 : 2;
  addTearDown(tester.view.reset);
  final app = MaterialApp(
    theme: ZoraTheme.dark(),
    builder: (context, child) => TvKeyMap(child: child!),
    home: child,
  );
  await tester.pumpWidget(
    providers.isEmpty
        ? app
        : MultiRepositoryProvider(providers: providers, child: app),
  );
}

/// Presses [key] like a remote: key down, then key up.
Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await settle(tester);
}

/// Pumps long enough for focus moves, route transitions and mock repository
/// delays, without waiting for image retries that never settle in tests.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// The debug label of the focused node, for readable expectations.
String? focusedLabel() => FocusManager.instance.primaryFocus?.debugLabel;

/// A demo-library session.
AuthenticatedSession demoSession() => AuthenticatedSession(
  serverConfig: ServerConfig(
    rawInput: 'https://demo.immichtv.local',
    serverUrl: Uri.parse('https://demo.immichtv.local'),
    apiUrl: Uri.parse('https://demo.immichtv.local/api'),
  ),
  accessToken: 'token',
  authMethod: ImmichAuthMethod.password,
  user: const UserProfile(id: 'demo', email: 'demo@immich.tv', name: 'Demo'),
);

/// Repositories for library screens, backed by the bundled demo data.
List<RepositoryProvider<Object>> libraryProviders({
  MediaRepository? media,
  AuthRepository? auth,
  ScreensaverPreferences? screensaver,
  HomePreferences? home,
  VoiceInput? voice,
}) => [
  RepositoryProvider<MediaRepository>.value(
    value: media ?? MockMediaRepository(),
  ),
  RepositoryProvider<SearchRepository>.value(
    value: switch (media) {
      null => MockMediaRepository(),
      final SearchRepository search => search,
      _ => const UnavailableSearchRepository(),
    },
  ),
  RepositoryProvider<HomeFeedRepository>.value(
    value: switch (media) {
      null => MockMediaRepository(),
      final HomeFeedRepository feed => feed,
      _ => const UnavailableHomeFeedRepository(),
    },
  ),
  RepositoryProvider<HomePreferences>.value(
    value: home ?? InMemoryHomePreferences(),
  ),
  RepositoryProvider<AssetDetailRepository>.value(
    value: const MockAssetDetailRepository(),
  ),
  RepositoryProvider<AssetImageRepository>.value(value: _NoopImages()),
  RepositoryProvider<HlsSessionRepository>.value(value: _NoHls()),
  RepositoryProvider<PlaybackPreferences>.value(value: _Prefs()),
  RepositoryProvider<ScreensaverPreferences>.value(
    value: screensaver ?? InMemoryScreensaverPreferences(),
  ),
  RepositoryProvider<VoiceInput>.value(
    value: voice ?? const UnavailableVoiceInput(),
  ),
  RepositoryProvider<SystemScreensaver>.value(
    value: const UnsupportedSystemScreensaver(),
  ),
  RepositoryProvider<HdrPlaybackPreference>.value(
    value: InMemoryHdrPlaybackPreference(),
  ),
  if (auth != null) RepositoryProvider<AuthRepository>.value(value: auth),
];

class _NoopImages implements AssetImageRepository {
  @override
  Future<void> prefetchImages({
    required List<List<String>> urls,
    required String accessToken,
    required ImmichAuthMethod authMethod,
  }) async {}
}

class _NoHls implements HlsSessionRepository {
  @override
  Future<String?> resolveSessionId(
    String mainPlaylistUrl, {
    required Map<String, String> headers,
  }) async => null;

  @override
  Future<void> endSession({
    required String mainPlaylistUrl,
    required String sessionId,
    required Map<String, String> headers,
  }) async {}
}

class _Prefs implements PlaybackPreferences {
  bool _hls = true;

  @override
  bool get hlsEnabled => _hls;

  @override
  Future<void> load() async {}

  @override
  Future<void> setHlsEnabled(bool enabled) async => _hls = enabled;
}

/// Unmounts the app so view models cancel their refresh timers before the
/// test's pending-timer check, then lets image retry timers run out.
Future<void> endTv(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 30));
}
