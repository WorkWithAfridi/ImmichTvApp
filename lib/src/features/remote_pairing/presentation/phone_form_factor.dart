import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The full app exposes Remote mode only on compact native phone layouts.
///
/// Using the shortest side keeps a phone eligible when it is rotated. The width
/// cap also excludes TV viewports whose Android density-scaled logical width is
/// smaller than their physical resolution.
/// Windows at least this wide are treated as a TV or desktop, never a phone.
const double phoneMaxWidth = 900;

bool isPhoneFormFactor(
  Size size, {
  required TargetPlatform platform,
  bool isWeb = kIsWeb,
}) {
  if (isWeb ||
      (platform != TargetPlatform.android && platform != TargetPlatform.iOS)) {
    return false;
  }
  return size.width < phoneMaxWidth && size.shortestSide < 600;
}
