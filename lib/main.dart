import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'app.dart';
import 'src/features/screensaver/data/system_screensaver_loader.dart';
import 'src/features/screensaver/presentation/system_screensaver_app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final imageCache = PaintingBinding.instance.imageCache;
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    imageCache.maximumSize = 40;
    imageCache.maximumSizeBytes = 32 << 20;
  } else {
    imageCache.maximumSize = 72;
    imageCache.maximumSizeBytes = 64 << 20;
  }
  unawaited(_enableWakelockIfSupported());
  runImmichTvApp();
}

Future<void> _enableWakelockIfSupported() async {
  try {
    await WakelockPlus.enable();
  } catch (_) {
    // Mobile browsers can reject wake-lock requests during startup. Rendering
    // the app is more important; native platforms can still enable it.
  }
}

/// Entry point for the Android TV system screensaver (`ImmichDreamService`).
/// It runs in its own engine while the app is closed: no wake lock, no
/// phone pairing, just the screensaver.
@pragma('vm:entry-point')
void screensaverMain() {
  WidgetsFlutterBinding.ensureInitialized();
  final imageCache = PaintingBinding.instance.imageCache;
  imageCache.maximumSize = 12;
  imageCache.maximumSizeBytes = 32 << 20;
  runApp(const SystemScreensaverApp(loader: loadSystemScreensaver));
}
