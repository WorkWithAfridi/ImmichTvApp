import 'package:flutter/material.dart';

import '../../../core/design_system/theme/zora_theme.dart';
import '../../../core/domain/entities/asset_summary.dart';
import '../../../core/domain/entities/authenticated_session.dart';
import '../../../core/network/immich_dio_factory.dart';
import '../../../core/tv/tv_canvas.dart';
import '../../../platform/storage/platform_playback_preferences.dart';
import '../../../platform/storage/platform_profile_storage.dart';
import '../../../platform/storage/platform_screensaver_preferences.dart';
import '../../../platform/storage/platform_session_storage.dart';
import '../../../platform/storage/session_storage.dart';
import '../../auth/data/immich_auth_repository.dart';
import '../../library/data/immich_media_repository.dart';
import '../../onboarding/data/immich_server_capabilities_repository.dart';
import '../domain/screensaver_feed.dart';
import 'screensaver_screen.dart';

/// What the system screensaver shows: photos and the session that loads them.
class SystemScreensaverContent {
  const SystemScreensaverContent({required this.session, required this.photos});

  final AuthenticatedSession session;
  final List<AssetSummary> photos;
}

typedef SystemScreensaverLoader = Future<SystemScreensaverContent?> Function();

/// Runs inside the Android TV `DreamService` while the app is closed.
///
/// Shows the clock straight away, then the chosen profile's photos once they
/// load. Without a chosen profile, or when it now has a PIN, was removed or
/// cannot reach its server, it stays a clock: nothing private appears on a TV
/// that nobody has unlocked.
class SystemScreensaverApp extends StatefulWidget {
  const SystemScreensaverApp({super.key, this.loader = loadSystemScreensaver});

  final SystemScreensaverLoader loader;

  @override
  State<SystemScreensaverApp> createState() => _SystemScreensaverAppState();
}

class _SystemScreensaverAppState extends State<SystemScreensaverApp> {
  SystemScreensaverContent? _content;

  @override
  void initState() {
    super.initState();
    widget.loader().then((content) {
      if (mounted && content != null) setState(() => _content = content);
    }, onError: (Object _) {});
  }

  @override
  Widget build(BuildContext context) {
    final content = _content;
    return MaterialApp(
      title: 'Immich TV',
      debugShowCheckedModeBanner: false,
      theme: ZoraTheme.dark(),
      builder: (context, child) => TvCanvas(child: child!),
      home: ScreensaverScreen(
        key: ValueKey(content?.session.user.id),
        assets: content?.photos ?? const [],
        accessToken: content?.session.accessToken ?? '',
        authMethod: content?.session.authMethod ?? ScreensaverScreen.noAuth,
      ),
    );
  }
}

/// The system screensaver's own session, kept apart from the app's.
SessionStorage systemScreensaverSessionStorage() =>
    PlatformSessionStorage(keyPrefix: 'immichtv.screensaver.session');

/// Loads the chosen profile's photos, reusing the screensaver's cached session
/// so each start does not open a new session on the server.
///
/// The profile is checked first every time: once it has a PIN or is removed,
/// the cached session is dropped and nothing loads.
Future<SystemScreensaverContent?> loadSystemScreensaver() async {
  final preferences = PlatformScreensaverPreferences();
  await preferences.load();
  final settings = preferences.settings.value;
  final profileId = settings.systemProfileId;
  final cache = systemScreensaverSessionStorage();
  if (profileId == null) {
    await cache.clearSession();
    return null;
  }

  final profileStorage = PlatformProfileStorage();
  final profiles = await profileStorage.readProfiles();
  final profile = profiles.where((p) => p.id == profileId).firstOrNull;
  if (profile == null || profile.pinEnabled) {
    await cache.clearSession();
    return null;
  }

  final playback = PlatformPlaybackPreferences();
  await playback.load();
  final media = ImmichMediaRepository(
    dio: ImmichDioFactory.create(),
    playbackPreferences: playback,
  );

  final cached = await cache.readSession();
  if (cached != null &&
      cached.user.email.toLowerCase() == profile.email.toLowerCase() &&
      cached.serverConfig.serverUrl == profile.serverConfig.serverUrl) {
    final photos = await ScreensaverFeed(media, cached).load(settings.source);
    // An expired session yields nothing; sign in again below.
    if (photos.isNotEmpty) {
      return SystemScreensaverContent(session: cached, photos: photos);
    }
  }

  final auth = ImmichAuthRepository(
    dio: ImmichDioFactory.create(),
    profileStorage: profileStorage,
    capabilitiesRepository: ImmichServerCapabilitiesRepository(
      dio: ImmichDioFactory.create(),
    ),
  );
  final session = await auth.signInWithSavedProfile(profileId: profileId);
  await cache.saveSession(session);
  final photos = await ScreensaverFeed(media, session).load(settings.source);
  return SystemScreensaverContent(session: session, photos: photos);
}
