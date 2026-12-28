import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/domain/repositories/screensaver_preferences.dart';

class PlatformScreensaverPreferences implements ScreensaverPreferences {
  PlatformScreensaverPreferences();

  final _settings = ValueNotifier(const ScreensaverSettings());

  @override
  ValueListenable<ScreensaverSettings> get settings => _settings;

  /// Shared instance used when no explicit instance is injected.
  static final shared = PlatformScreensaverPreferences();

  static const _idleMinutesKey = 'immichtv.screensaver.idleMinutes';
  static const _sourceKey = 'immichtv.screensaver.source';
  static const _systemProfileKey = 'immichtv.screensaver.systemProfileId';

  @override
  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _settings.value = ScreensaverSettings(
        idleMinutes:
            prefs.getInt(_idleMinutesKey) ??
            ScreensaverSettings.defaultIdleMinutes,
        source: ScreensaverSource.fromName(prefs.getString(_sourceKey)),
        systemProfileId: prefs.getString(_systemProfileKey),
      );
    } catch (_) {
      // Keep the defaults when preferences are unavailable.
    }
  }

  @override
  Future<void> update(ScreensaverSettings settings) async {
    _settings.value = settings;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_idleMinutesKey, settings.idleMinutes);
      await prefs.setString(_sourceKey, settings.source.name);
      final profileId = settings.systemProfileId;
      if (profileId == null) {
        await prefs.remove(_systemProfileKey);
      } else {
        await prefs.setString(_systemProfileKey, profileId);
      }
    } catch (_) {
      // The in-memory value still applies for this session.
    }
  }
}
