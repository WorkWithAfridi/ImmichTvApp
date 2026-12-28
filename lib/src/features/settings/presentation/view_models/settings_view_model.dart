import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../../core/domain/entities/authenticated_session.dart';
import '../../../../core/domain/repositories/auth_repository.dart';
import '../../../../core/domain/repositories/playback_preferences.dart';
import '../../../../core/domain/repositories/screensaver_preferences.dart';
import '../../../../core/domain/repositories/system_screensaver.dart';
import 'settings_state.dart';

class SettingsViewModel extends Cubit<SettingsState> {
  SettingsViewModel({
    required AuthRepository authRepository,
    required AuthenticatedSession session,
    required PlaybackPreferences playbackPreferences,
    ScreensaverPreferences? screensaverPreferences,
    SystemScreensaver systemScreensaver = const UnsupportedSystemScreensaver(),
  }) : _authRepository = authRepository,
       _session = session,
       _playbackPreferences = playbackPreferences,
       _screensaverPreferences =
           screensaverPreferences ?? InMemoryScreensaverPreferences(),
       _systemScreensaver = systemScreensaver,
       super(
         SettingsState(
           screensaver:
               (screensaverPreferences?.settings.value) ??
               const ScreensaverSettings(),
           systemScreensaverSupported: systemScreensaver.isSupported,
         ),
       ) {
    _screensaverPreferences.settings.addListener(_onScreensaverChanged);
  }

  final AuthRepository _authRepository;
  final AuthenticatedSession _session;
  final PlaybackPreferences _playbackPreferences;
  final ScreensaverPreferences _screensaverPreferences;
  final SystemScreensaver _systemScreensaver;

  Future<void> load() async {
    emit(state.copyWith(status: SettingsStatus.loading, clearError: true));
    try {
      final profiles = await _authRepository.getSavedProfiles();
      for (final profile in profiles) {
        if (profile.email.toLowerCase() == _session.user.email.toLowerCase() &&
            profile.serverConfig.serverUrl.toString() ==
                _session.serverConfig.serverUrl.toString()) {
          emit(
            state.copyWith(
              status: SettingsStatus.idle,
              profileId: profile.id,
              pinEnabled: profile.pinEnabled,
              hlsEnabled: _playbackPreferences.hlsEnabled,
              isLoaded: true,
            ),
          );
          return;
        }
      }
      emit(
        state.copyWith(
          status: SettingsStatus.failure,
          isLoaded: true,
          hlsEnabled: _playbackPreferences.hlsEnabled,
          errorMessage: 'This profile is no longer saved on this device.',
        ),
      );
    } catch (error) {
      emit(
        state.copyWith(
          status: SettingsStatus.failure,
          isLoaded: true,
          errorMessage: _messageFor(error),
        ),
      );
    }
  }

  Future<bool> setPinEnabled(bool enabled, {String? pin}) async {
    final profileId = state.profileId;
    if (profileId == null) {
      emit(
        state.copyWith(
          status: SettingsStatus.failure,
          errorMessage: 'This profile is no longer saved on this device.',
        ),
      );
      return false;
    }

    emit(state.copyWith(status: SettingsStatus.saving, clearError: true));
    try {
      await _authRepository.setProfilePin(
        profileId: profileId,
        enabled: enabled,
        pin: pin,
      );
      emit(
        state.copyWith(
          status: SettingsStatus.idle,
          pinEnabled: enabled,
          clearMessage: true,
          message: enabled ? 'PIN protection is on.' : 'PIN protection is off.',
        ),
      );
      return true;
    } catch (error) {
      emit(
        state.copyWith(
          status: SettingsStatus.failure,
          errorMessage: _messageFor(error),
        ),
      );
      return false;
    }
  }

  Future<void> setHlsEnabled(bool enabled) async {
    await _playbackPreferences.setHlsEnabled(enabled);
    emit(
      state.copyWith(
        hlsEnabled: enabled,
        clearMessage: true,
        clearError: true,
        message: enabled
            ? 'Adaptive streaming is on. It will be used on supported servers the next time media loads.'
            : 'Adaptive streaming is off.',
      ),
    );
  }

  /// Steps "Start after" to the next idle time; the last choice wraps to Off.
  Future<void> cycleScreensaverDelay() {
    const choices = ScreensaverSettings.idleChoices;
    final current = state.screensaver;
    final next =
        choices[(choices.indexOf(current.idleMinutes) + 1) % choices.length];
    return _screensaverPreferences.update(current.copyWith(idleMinutes: next));
  }

  Future<void> cycleScreensaverSource() {
    const sources = ScreensaverSource.values;
    final current = state.screensaver;
    final next = sources[(current.source.index + 1) % sources.length];
    return _screensaverPreferences.update(current.copyWith(source: next));
  }

  /// Uses this profile's photos as the TV's own screensaver, then opens the
  /// TV settings where it is chosen. Turning it off also drops the session
  /// the system screensaver kept.
  Future<void> setSystemScreensaver(bool enabled) async {
    final profileId = state.profileId;
    if (profileId == null || state.pinEnabled) return;
    final current = state.screensaver;
    if (enabled) {
      await _screensaverPreferences.update(
        current.copyWith(systemProfileId: profileId),
      );
      await _systemScreensaver.openSettings();
    } else {
      await _screensaverPreferences.update(
        current.copyWith(clearSystemProfile: true),
      );
      await _systemScreensaver.forgetSession();
    }
  }

  void _onScreensaverChanged() {
    if (isClosed) return;
    emit(state.copyWith(screensaver: _screensaverPreferences.settings.value));
  }

  @override
  Future<void> close() {
    _screensaverPreferences.settings.removeListener(_onScreensaverChanged);
    return super.close();
  }

  void clearMessage() {
    if (state.message != null || state.errorMessage != null) {
      emit(state.copyWith(clearMessage: true, clearError: true));
    }
  }

  String _messageFor(Object error) {
    return error is AppException
        ? error.message
        : 'We could not update this setting right now.';
  }
}
