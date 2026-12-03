import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The full app exposes Remote mode only on compact native phone layouts.
///
/// Using the shortest side keeps a phone eligible when it is rotated, while a
/// tablet or TV-class viewport stays in the library/TV experience.
bool isPhoneFormFactor(
  Size size, {
  required TargetPlatform platform,
  bool isWeb = kIsWeb,
}) {
  if (isWeb ||
      (platform != TargetPlatform.android && platform != TargetPlatform.iOS)) {
    return false;
  }
  return size.shortestSide < 600;
}
