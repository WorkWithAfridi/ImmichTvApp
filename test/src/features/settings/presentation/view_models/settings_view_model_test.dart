import 'package:flutter_test/flutter_test.dart';
import 'package:immichtv/src/core/domain/entities/authenticated_session.dart';
import 'package:immichtv/src/core/domain/entities/saved_profile.dart';
import 'package:immichtv/src/core/domain/entities/server_config.dart';
import 'package:immichtv/src/core/domain/entities/user_profile.dart';
import 'package:immichtv/src/core/domain/repositories/auth_repository.dart';
import 'package:immichtv/src/core/domain/repositories/playback_preferences.dart';
import 'package:immichtv/src/core/domain/repositories/screensaver_preferences.dart';
import 'package:immichtv/src/core/domain/repositories/system_screensaver.dart';
import 'package:immichtv/src/features/settings/presentation/view_models/settings_view_model.dart';

void main() {
  test('load resolves the current saved profile and its PIN state', () async {
    final repository = _FakeAuthRepository(
      profile: _savedProfile(pinEnabled: true),
    );
    final cubit = SettingsViewModel(
      authRepository: repository,
      session: _session(),
      playbackPreferences: InMemoryPlaybackPreferences(),
    );
    addTearDown(cubit.close);

    await cubit.load();

    expect(cubit.state.isLoaded, isTrue);
    expect(cubit.state.profileId, 'profile-1');
    expect(cubit.state.pinEnabled, isTrue);
  });

  test('setPinEnabled updates the repository and the cubit state', () async {
    final repository = _FakeAuthRepository(
      profile: _savedProfile(pinEnabled: false),
    );
    final cubit = SettingsViewModel(
      authRepository: repository,
      session: _session(),
      playbackPreferences: InMemoryPlaybackPreferences(),
    );
    addTearDown(cubit.close);
    await cubit.load();

    final enabled = await cubit.setPinEnabled(true, pin: '2580');
    expect(enabled, isTrue);
    expect(cubit.state.pinEnabled, isTrue);
    expect(repository.lastPin, '2580');
    expect(repository.lastEnabled, isTrue);

    final disabled = await cubit.setPinEnabled(false);
    expect(disabled, isTrue);
    expect(cubit.state.pinEnabled, isFalse);
    expect(repository.lastEnabled, isFalse);
  });

  test('HLS toggle persists the preference and updates the state', () async {
    final preferences = _FakePlaybackPreferences();
    final cubit = SettingsViewModel(
      authRepository: _FakeAuthRepository(
        profile: _savedProfile(pinEnabled: false),
      ),
      session: _session(),
      playbackPreferences: preferences,
    );
    addTearDown(cubit.close);

    await cubit.load();
    expect(cubit.state.hlsEnabled, isFalse);

    await cubit.setHlsEnabled(true);
    expect(cubit.state.hlsEnabled, isTrue);
    expect(preferences.hlsEnabled, isTrue);

    await cubit.setHlsEnabled(false);
    expect(cubit.state.hlsEnabled, isFalse);
    expect(preferences.hlsEnabled, isFalse);
  });

  test('screensaver rows cycle and follow saved preferences', () async {
    final preferences = InMemoryScreensaverPreferences();
    final cubit = SettingsViewModel(
      authRepository: _FakeAuthRepository(
        profile: _savedProfile(pinEnabled: false),
      ),
      session: _session(),
      playbackPreferences: InMemoryPlaybackPreferences(),
      screensaverPreferences: preferences,
    );
    addTearDown(cubit.close);

    expect(cubit.state.screensaver.idleMinutes, 10);
    await cubit.cycleScreensaverDelay();
    expect(cubit.state.screensaver.idleMinutes, 15);
    expect(preferences.settings.value.idleMinutes, 15);

    await cubit.cycleScreensaverSource();
    expect(cubit.state.screensaver.source, ScreensaverSource.favorites);

    // The last choice wraps round to Off.
    await cubit.cycleScreensaverDelay();
    await cubit.cycleScreensaverDelay();
    expect(cubit.state.screensaver.enabled, isFalse);
  });

  test(
    'system screensaver uses this profile and forgets it when off',
    () async {
      final system = _FakeSystemScreensaver();
      final preferences = InMemoryScreensaverPreferences();
      final cubit = SettingsViewModel(
        authRepository: _FakeAuthRepository(
          profile: _savedProfile(pinEnabled: false),
        ),
        session: _session(),
        playbackPreferences: InMemoryPlaybackPreferences(),
        screensaverPreferences: preferences,
        systemScreensaver: system,
      );
      addTearDown(cubit.close);
      await cubit.load();
      expect(cubit.state.systemScreensaverSupported, isTrue);

      await cubit.setSystemScreensaver(true);
      expect(cubit.state.systemScreensaverOn, isTrue);
      expect(preferences.settings.value.systemProfileId, 'profile-1');
      expect(system.openedSettings, 1);

      await cubit.setSystemScreensaver(false);
      expect(cubit.state.systemScreensaverOn, isFalse);
      expect(system.forgotSession, 1);
    },
  );

  test('a profile with a PIN never becomes the system screensaver', () async {
    final system = _FakeSystemScreensaver();
    final cubit = SettingsViewModel(
      authRepository: _FakeAuthRepository(
        profile: _savedProfile(pinEnabled: true),
      ),
      session: _session(),
      playbackPreferences: InMemoryPlaybackPreferences(),
      screensaverPreferences: InMemoryScreensaverPreferences(),
      systemScreensaver: system,
    );
    addTearDown(cubit.close);
    await cubit.load();

    await cubit.setSystemScreensaver(true);
    expect(cubit.state.systemScreensaverOn, isFalse);
    expect(system.openedSettings, 0);
  });
}

class _FakeSystemScreensaver implements SystemScreensaver {
  int openedSettings = 0;
  int forgotSession = 0;

  @override
  bool get isSupported => true;

  @override
  Future<bool> openSettings() async {
    openedSettings++;
    return true;
  }

  @override
  Future<void> forgetSession() async => forgotSession++;
}

class _FakePlaybackPreferences implements PlaybackPreferences {
  bool _hlsEnabled = false;

  @override
  bool get hlsEnabled => _hlsEnabled;

  @override
  Future<void> load() async {}

  @override
  Future<void> setHlsEnabled(bool enabled) async => _hlsEnabled = enabled;
}

class _FakeAuthRepository implements AuthRepository {
  _FakeAuthRepository({required this.profile});

  SavedProfile profile;
  bool? lastEnabled;
  String? lastPin;

  @override
  Future<List<SavedProfile>> getSavedProfiles() async => [profile];

  @override
  Future<void> saveProfile({
    required AuthenticatedSession session,
    String? password,
    String? apiKey,
    String? pin,
  }) async {}

  @override
  Future<AuthenticatedSession> signIn({
    required ServerConfig serverConfig,
    required String email,
    required String password,
  }) async => _session();

  @override
  Future<AuthenticatedSession> signInWithApiKey({
    required ServerConfig serverConfig,
    required String apiKey,
  }) async => _session();

  @override
  Future<AuthenticatedSession> signInWithSavedProfile({
    required String profileId,
    String? pin,
  }) async => _session();

  @override
  Future<void> setProfilePin({
    required String profileId,
    required bool enabled,
    String? pin,
  }) async {
    lastEnabled = enabled;
    lastPin = pin;
    profile = profile.copyWith(pinEnabled: enabled);
  }

  @override
  Future<void> signOut() async {}
}

AuthenticatedSession _session() {
  const serverUrl = 'https://photos.example.com';
  return AuthenticatedSession(
    serverConfig: ServerConfig(
      rawInput: serverUrl,
      serverUrl: Uri.parse(serverUrl),
      apiUrl: Uri.parse('$serverUrl/api'),
    ),
    accessToken: 'token',
    user: const UserProfile(
      id: 'user-1',
      email: 'owner@example.com',
      name: 'Owner',
    ),
  );
}

SavedProfile _savedProfile({required bool pinEnabled}) {
  return SavedProfile(
    id: 'profile-1',
    name: 'Owner',
    email: 'owner@example.com',
    serverConfig: _session().serverConfig,
    lastUsedAt: DateTime(2026),
    pinEnabled: pinEnabled,
  );
}
