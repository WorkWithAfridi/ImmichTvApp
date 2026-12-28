/// Speech to text for search, through the platform's own recognizer.
///
/// The recognizer app owns the microphone and its permission, so Immich TV
/// itself never records audio. Optional: everything works without it.
abstract class VoiceInput {
  /// Whether this device has a speech recognizer to hand off to.
  Future<bool> isAvailable();

  /// Shows the platform's listening screen and returns what was said, or
  /// null when the user cancels, nothing was heard, or it is unavailable.
  Future<String?> listen({String? prompt});
}

/// For platforms and tests without speech recognition.
class UnavailableVoiceInput implements VoiceInput {
  const UnavailableVoiceInput();

  @override
  Future<bool> isAvailable() async => false;

  @override
  Future<String?> listen({String? prompt}) async => null;
}
