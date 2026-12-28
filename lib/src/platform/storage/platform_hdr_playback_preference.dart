import 'package:shared_preferences/shared_preferences.dart';

import '../../features/viewer/domain/hdr_playback_preference.dart';

class PlatformHdrPlaybackPreference extends HdrPlaybackPreference {
  const PlatformHdrPlaybackPreference();

  static const storageKey = 'viewer_hdr_playback_enabled';

  @override
  Future<bool> load() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getBool(storageKey) ?? false;
  }

  @override
  Future<void> save(bool enabled) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(storageKey, enabled);
  }
}
