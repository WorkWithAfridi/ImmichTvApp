import '../../../core/network/immich_dio_factory.dart';
import '../../../platform/screensaver/system_screensaver_channel.dart';
import '../../../platform/storage/platform_playback_preferences.dart';
import '../../../platform/storage/platform_profile_storage.dart';
import '../../../platform/storage/platform_screensaver_preferences.dart';
import '../../auth/data/immich_auth_repository.dart';
import '../../library/data/immich_media_repository.dart';
import '../../onboarding/data/immich_server_capabilities_repository.dart';
import '../domain/screensaver_feed.dart';
import '../domain/system_screensaver_content.dart';

/// Loads the chosen profile's photos for the system screensaver, reusing its
/// cached session so each start does not open a new session on the server.
///
/// This is the composition root of the screensaver engine, which runs without
/// the app's providers. The profile is checked first every time: once it has
/// a PIN or is removed, the cached session is dropped and nothing loads.
Future<SystemScreensaverContent?> loadSystemScreensaver() async {
  final preferences = PlatformScreensaverPreferences();
  await preferences.load();
  final settings = preferences.settings.value;
  final profileId = settings.systemProfileId;
  final cache = PlatformSystemScreensaver.sessionStorage();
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
