import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Android TV system screensaver ("Ambient mode" / "Screen saver") helpers.
abstract final class SystemScreensaverChannel {
  static const _channel = MethodChannel('immichtv/system_screensaver');

  /// Only Android TV runs the app's `DreamService`.
  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Opens the TV's screensaver settings so the user can choose Immich TV.
  /// Returns false when the device hides that screen; then the user has to
  /// find it in Settings themselves.
  static Future<bool> openSystemSettings() async {
    if (!isSupported) return false;
    try {
      return await _channel.invokeMethod<bool>('openSettings') ?? false;
    } catch (_) {
      return false;
    }
  }
}
