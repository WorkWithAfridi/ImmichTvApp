/// Persisted playback options that are not tied to a single saved profile.
abstract class PlaybackPreferences {
  bool get hlsEnabled;

  Future<void> load();

  Future<void> setHlsEnabled(bool enabled);
}

/// Non-persistent preferences for tests and previews.
class InMemoryPlaybackPreferences implements PlaybackPreferences {
  InMemoryPlaybackPreferences({bool hlsEnabled = false})
    : _hlsEnabled = hlsEnabled;

  bool _hlsEnabled;

  @override
  bool get hlsEnabled => _hlsEnabled;

  @override
  Future<void> load() async {}

  @override
  Future<void> setHlsEnabled(bool enabled) async => _hlsEnabled = enabled;
}
