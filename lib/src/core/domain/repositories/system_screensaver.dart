/// The TV's own screensaver (Android TV `DreamService`), which shows a chosen
/// profile's photos while the app is closed.
abstract class SystemScreensaver {
  /// Only Android TV runs the app's screensaver service.
  bool get isSupported;

  /// Opens the TV's screensaver settings so the user can choose this app.
  /// Returns false when the device hides that screen.
  Future<bool> openSettings();

  /// Drops the session the system screensaver keeps for itself.
  Future<void> forgetSession();
}

/// For platforms without a system screensaver, tests and previews.
class UnsupportedSystemScreensaver implements SystemScreensaver {
  const UnsupportedSystemScreensaver();

  @override
  bool get isSupported => false;

  @override
  Future<bool> openSettings() async => false;

  @override
  Future<void> forgetSession() async {}
}
