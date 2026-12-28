/// Whether videos play in HDR when the TV supports it. Off by default:
/// tone-mapping on many TVs looks worse than SDR.
abstract class HdrPlaybackPreference {
  const HdrPlaybackPreference();

  Future<bool> load();

  Future<void> save(bool enabled);
}

/// Remembers the choice until the app closes; for tests and previews.
class InMemoryHdrPlaybackPreference extends HdrPlaybackPreference {
  InMemoryHdrPlaybackPreference({this.enabled = false});

  bool enabled;

  @override
  Future<bool> load() async => enabled;

  @override
  Future<void> save(bool enabled) async => this.enabled = enabled;
}
