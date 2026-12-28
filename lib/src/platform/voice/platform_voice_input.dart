import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../core/domain/repositories/voice_input.dart';

/// Android's `RecognizerIntent`, through `MainActivity`. Other platforms
/// report it unavailable.
class PlatformVoiceInput implements VoiceInput {
  const PlatformVoiceInput();

  static const _channel = MethodChannel('immichtv/voice_input');

  bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<bool> isAvailable() async {
    if (!_supported) return false;
    try {
      return await _channel.invokeMethod<bool>('isAvailable') ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<String?> listen({String? prompt}) async {
    if (!_supported) return null;
    try {
      final text = await _channel.invokeMethod<String>('listen', {
        'prompt': ?prompt,
      });
      final trimmed = text?.trim();
      return trimmed == null || trimmed.isEmpty ? null : trimmed;
    } catch (_) {
      return null;
    }
  }
}
