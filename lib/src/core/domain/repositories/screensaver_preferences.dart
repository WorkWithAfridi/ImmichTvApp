import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';

/// Where the screensaver takes its photos from. Each source falls back to the
/// whole library when it has no photos.
enum ScreensaverSource {
  memories('Memories'),
  favorites('Favorites'),
  library('Whole library');

  const ScreensaverSource(this.label);

  final String label;

  static ScreensaverSource fromName(String? name) => ScreensaverSource.values
      .firstWhere((s) => s.name == name, orElse: () => memories);
}

class ScreensaverSettings extends Equatable {
  const ScreensaverSettings({
    this.idleMinutes = defaultIdleMinutes,
    this.source = ScreensaverSource.memories,
    this.systemProfileId,
  });

  /// The app holds a wake lock so photos stay up, which also stops the TV's
  /// own screensaver. Starting ours by default protects panels from burn-in.
  static const defaultIdleMinutes = 10;

  /// Choices offered in Settings; 0 turns the screensaver off.
  static const idleChoices = <int>[0, 5, 10, 15, 30];

  final int idleMinutes;
  final ScreensaverSource source;

  /// The saved profile whose photos the Android TV system screensaver shows
  /// while the app is closed, or null when that is off. Only profiles without
  /// a PIN can be used; the screensaver shows just a clock otherwise.
  final String? systemProfileId;

  bool get enabled => idleMinutes > 0;

  Duration get idleTimeout => Duration(minutes: idleMinutes);

  ScreensaverSettings copyWith({
    int? idleMinutes,
    ScreensaverSource? source,
    String? systemProfileId,
    bool clearSystemProfile = false,
  }) {
    return ScreensaverSettings(
      idleMinutes: idleMinutes ?? this.idleMinutes,
      source: source ?? this.source,
      systemProfileId: clearSystemProfile
          ? null
          : systemProfileId ?? this.systemProfileId,
    );
  }

  @override
  List<Object?> get props => [idleMinutes, source, systemProfileId];
}

/// Device-wide screensaver options. Listen to [settings] to react to changes
/// from Settings. (Not a `Listenable` itself: providers reject those.)
abstract class ScreensaverPreferences {
  ValueListenable<ScreensaverSettings> get settings;

  Future<void> load();

  Future<void> update(ScreensaverSettings settings);
}

/// Non-persistent preferences for tests and previews.
class InMemoryScreensaverPreferences implements ScreensaverPreferences {
  InMemoryScreensaverPreferences([
    ScreensaverSettings initial = const ScreensaverSettings(),
  ]) : _settings = ValueNotifier(initial);

  final ValueNotifier<ScreensaverSettings> _settings;

  @override
  ValueListenable<ScreensaverSettings> get settings => _settings;

  @override
  Future<void> load() async {}

  @override
  Future<void> update(ScreensaverSettings settings) async =>
      _settings.value = settings;
}
