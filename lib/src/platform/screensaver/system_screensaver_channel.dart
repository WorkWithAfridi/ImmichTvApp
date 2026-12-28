import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../core/domain/repositories/system_screensaver.dart';
import '../storage/platform_session_storage.dart';
import '../storage/session_storage.dart';

/// Android TV system screensaver ("Ambient mode" / "Screen saver").
class PlatformSystemScreensaver implements SystemScreensaver {
  const PlatformSystemScreensaver();

  static const _channel = MethodChannel('immichtv/system_screensaver');

  /// The system screensaver's own session, kept apart from the app's.
  static SessionStorage sessionStorage() =>
      PlatformSessionStorage(keyPrefix: 'immichtv.screensaver.session');

  @override
  bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<bool> openSettings() async {
    if (!isSupported) return false;
    try {
      return await _channel.invokeMethod<bool>('openSettings') ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> forgetSession() async {
    try {
      await sessionStorage().clearSession();
    } catch (_) {
      // Nothing cached, or secure storage is unavailable: nothing to forget.
    }
  }
}
