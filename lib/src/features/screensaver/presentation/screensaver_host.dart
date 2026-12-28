import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/domain/entities/authenticated_session.dart';
import '../../../core/domain/repositories/media_repository.dart';
import '../../../core/domain/repositories/screensaver_preferences.dart';
import '../domain/screensaver_feed.dart';
import 'screensaver_screen.dart';

/// Starts the screensaver after the idle time chosen in Settings.
///
/// Any key, pointer movement or focus change (the phone remote moves focus)
/// counts as activity. It only starts while [child]'s route is on top, so a
/// playing video, an open photo or a running slideshow is never covered.
class ScreensaverHost extends StatefulWidget {
  const ScreensaverHost({
    super.key,
    required this.session,
    required this.child,
  });

  final AuthenticatedSession session;
  final Widget child;

  /// Starts the screensaver now, e.g. from the Settings preview row.
  static Future<void> startNow(BuildContext context) async =>
      context.findAncestorStateOfType<_ScreensaverHostState>()?._start();

  @override
  State<ScreensaverHost> createState() => _ScreensaverHostState();
}

class _ScreensaverHostState extends State<ScreensaverHost> {
  late final ScreensaverPreferences _preferences;
  Timer? _idle;
  bool _showing = false;

  @override
  void initState() {
    super.initState();
    _preferences = context.read<ScreensaverPreferences>();
    _preferences.settings.addListener(_restart);
    HardwareKeyboard.instance.addHandler(_onKey);
    FocusManager.instance.addListener(_restart);
    _restart();
  }

  @override
  void dispose() {
    _idle?.cancel();
    _preferences.settings.removeListener(_restart);
    HardwareKeyboard.instance.removeHandler(_onKey);
    FocusManager.instance.removeListener(_restart);
    super.dispose();
  }

  bool _onKey(KeyEvent event) {
    _restart();
    return false; // Only watching; the key still goes where it was going.
  }

  void _restart() {
    _idle?.cancel();
    final settings = _preferences.settings.value;
    if (!settings.enabled || _showing) return;
    _idle = Timer(settings.idleTimeout, _onIdle);
  }

  void _onIdle() {
    if (!mounted) return;
    if (ModalRoute.of(context)?.isCurrent == false) {
      _restart(); // Something is open on top; check again later.
      return;
    }
    _start();
  }

  Future<void> _start() async {
    if (_showing) return;
    _showing = true;
    _idle?.cancel();
    try {
      final photos = await ScreensaverFeed(
        context.read<MediaRepository>(),
        widget.session,
      ).load(_preferences.settings.value.source);
      if (!mounted || photos.isEmpty) return;
      await ScreensaverScreen.show(
        context,
        assets: photos,
        accessToken: widget.session.accessToken,
        authMethod: widget.session.authMethod,
      );
    } finally {
      _showing = false;
      if (mounted) _restart();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _restart(),
      onPointerHover: (_) => _restart(),
      onPointerSignal: (_) => _restart(),
      child: widget.child,
    );
  }
}
