import 'package:flutter/material.dart';

import '../../../core/design_system/theme/zora_theme.dart';
import '../../../core/tv/tv_canvas.dart';
import '../domain/system_screensaver_content.dart';
import 'screensaver_screen.dart';

/// Runs inside the Android TV `DreamService` while the app is closed.
///
/// Shows the clock straight away, then the chosen profile's photos once they
/// load. Without a chosen profile, or when it now has a PIN, was removed or
/// cannot reach its server, it stays a clock: nothing private appears on a TV
/// that nobody has unlocked.
class SystemScreensaverApp extends StatefulWidget {
  const SystemScreensaverApp({super.key, required this.loader});

  final SystemScreensaverLoader loader;

  @override
  State<SystemScreensaverApp> createState() => _SystemScreensaverAppState();
}

class _SystemScreensaverAppState extends State<SystemScreensaverApp> {
  SystemScreensaverContent? _content;

  @override
  void initState() {
    super.initState();
    widget.loader().then((content) {
      if (mounted && content != null) setState(() => _content = content);
    }, onError: (Object _) {});
  }

  @override
  Widget build(BuildContext context) {
    final content = _content;
    return MaterialApp(
      title: 'Immich TV',
      debugShowCheckedModeBanner: false,
      theme: ZoraTheme.dark(),
      builder: (context, child) => TvCanvas(child: child!),
      home: ScreensaverScreen(
        key: ValueKey(content?.session.user.id),
        assets: content?.photos ?? const [],
        accessToken: content?.session.accessToken ?? '',
        authMethod: content?.session.authMethod ?? ScreensaverScreen.noAuth,
      ),
    );
  }
}
