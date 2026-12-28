import 'package:equatable/equatable.dart';

import '../../../../core/domain/repositories/screensaver_preferences.dart';

enum SettingsStatus { idle, loading, saving, failure }

class SettingsState extends Equatable {
  const SettingsState({
    this.status = SettingsStatus.idle,
    this.profileId,
    this.pinEnabled = false,
    this.hlsEnabled = false,
    this.isLoaded = false,
    this.screensaver = const ScreensaverSettings(),
    this.systemScreensaverSupported = false,
    this.errorMessage,
    this.message,
  });

  final SettingsStatus status;
  final String? profileId;
  final bool pinEnabled;
  final bool hlsEnabled;
  final bool isLoaded;
  final ScreensaverSettings screensaver;

  /// Whether this device runs the TV's own screensaver (Android TV).
  final bool systemScreensaverSupported;
  final String? errorMessage;
  final String? message;

  /// This profile's photos show as the TV's own screensaver. A profile with
  /// a PIN never does: nobody unlocks the TV before it starts.
  bool get systemScreensaverOn =>
      !pinEnabled &&
      profileId != null &&
      screensaver.systemProfileId == profileId;

  bool get isBusy =>
      status == SettingsStatus.loading || status == SettingsStatus.saving;

  SettingsState copyWith({
    SettingsStatus? status,
    String? profileId,
    bool? pinEnabled,
    bool? hlsEnabled,
    bool? isLoaded,
    ScreensaverSettings? screensaver,
    String? errorMessage,
    String? message,
    bool clearProfileId = false,
    bool clearError = false,
    bool clearMessage = false,
  }) {
    return SettingsState(
      status: status ?? this.status,
      profileId: clearProfileId ? null : (profileId ?? this.profileId),
      pinEnabled: pinEnabled ?? this.pinEnabled,
      hlsEnabled: hlsEnabled ?? this.hlsEnabled,
      isLoaded: isLoaded ?? this.isLoaded,
      screensaver: screensaver ?? this.screensaver,
      systemScreensaverSupported: systemScreensaverSupported,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      message: clearMessage ? null : (message ?? this.message),
    );
  }

  @override
  List<Object?> get props => [
    status,
    profileId,
    pinEnabled,
    hlsEnabled,
    isLoaded,
    screensaver,
    systemScreensaverSupported,
    errorMessage,
    message,
  ];
}
