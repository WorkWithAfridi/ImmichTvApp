import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/design_system/components/authenticated_asset_image.dart';
import '../../../core/design_system/components/immich_logo.dart';
import '../../../core/design_system/components/ken_burns.dart';
import '../../../core/design_system/foundations/zora_colors.dart';
import '../../../core/design_system/foundations/zora_layout.dart';
import '../../../core/design_system/foundations/zora_typography.dart';
import '../../../core/domain/entities/asset_summary.dart';
import '../../../core/domain/entities/immich_auth_method.dart';

/// Full-screen photo screensaver with a slow pan and zoom, the time, and when
/// and where each photo was taken. Any key, click or touch closes it, and the
/// key that woke it does nothing else.
class ScreensaverScreen extends StatefulWidget {
  const ScreensaverScreen({
    super.key,
    required this.assets,
    required this.accessToken,
    this.authMethod = ImmichAuthMethod.password,
    this.interval = defaultInterval,
    this.clock = DateTime.now,
  });

  static const defaultInterval = Duration(seconds: 12);

  /// For an empty screensaver (just the clock); no image is requested.
  static const noAuth = ImmichAuthMethod.password;
  static const crossfade = Duration(milliseconds: 1600);

  final List<AssetSummary> assets;
  final String accessToken;
  final ImmichAuthMethod authMethod;
  final Duration interval;
  final DateTime Function() clock;

  static Future<void> show(
    BuildContext context, {
    required List<AssetSummary> assets,
    required String accessToken,
    ImmichAuthMethod authMethod = ImmichAuthMethod.password,
  }) {
    return Navigator.of(context).push(
      PageRouteBuilder<void>(
        settings: const RouteSettings(name: routeName),
        opaque: true,
        transitionDuration: const Duration(milliseconds: 800),
        reverseTransitionDuration: const Duration(milliseconds: 240),
        pageBuilder: (context, animation, secondaryAnimation) =>
            ScreensaverScreen(
              assets: assets,
              accessToken: accessToken,
              authMethod: authMethod,
            ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  static const routeName = 'screensaver';

  @override
  State<ScreensaverScreen> createState() => _ScreensaverScreenState();
}

class _ScreensaverScreenState extends State<ScreensaverScreen> {
  Timer? _advance;
  Timer? _clockTimer;
  int _index = 0;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    if (widget.assets.length > 1) {
      _advance = Timer.periodic(widget.interval, (_) => _next());
    }
    _scheduleClock();
  }

  void _scheduleClock() {
    final now = widget.clock();
    final untilNextMinute = Duration(seconds: 60 - now.second);
    _clockTimer = Timer(untilNextMinute, () {
      if (!mounted) return;
      setState(() {});
      _scheduleClock();
    });
  }

  void _next() {
    if (!mounted) return;
    setState(() => _index = (_index + 1) % widget.assets.length);
  }

  Widget _photo(AssetSummary asset) => AuthenticatedAssetImage(
    imageUrls: asset.displayUrls,
    accessToken: widget.accessToken,
    authMethod: widget.authMethod,
    requiresAuth: asset.requiresAuth,
    fit: BoxFit.contain,
    placeholderIcon: Icons.photo_outlined,
    filterQuality: FilterQuality.medium,
    loadingPlaceholder: const SizedBox.shrink(),
  );

  @override
  void dispose() {
    _advance?.cancel();
    _clockTimer?.cancel();
    super.dispose();
  }

  /// Back keys are left to the normal back handling, which pops this route
  /// and nothing else. Closing here as well would let Android's own back
  /// dispatch then act on the screen underneath.
  static final _backKeys = {
    LogicalKeyboardKey.goBack,
    LogicalKeyboardKey.browserBack,
    LogicalKeyboardKey.escape,
    LogicalKeyboardKey.gameButtonB,
  };

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (_backKeys.contains(event.logicalKey)) {
      _closing = true;
      return KeyEventResult.ignored;
    }
    if (event is KeyDownEvent) _close(swallow: event.physicalKey);
    // Everything else is ours while the screensaver is up.
    return KeyEventResult.handled;
  }

  void _close({PhysicalKeyboardKey? swallow}) {
    if (_closing) return;
    _closing = true;
    if (swallow != null) _swallowRestOfPress(swallow);
    Navigator.of(context).maybePop();
  }

  /// The key that woke the screen must not also press whatever is focused
  /// underneath once the screensaver has gone.
  static void _swallowRestOfPress(PhysicalKeyboardKey key) {
    late KeyEventResult Function(KeyEvent) handler;
    handler = (event) {
      if (event.physicalKey != key) return KeyEventResult.ignored;
      if (event is KeyUpEvent) {
        FocusManager.instance.removeEarlyKeyEventHandler(handler);
      }
      return KeyEventResult.handled;
    };
    FocusManager.instance.addEarlyKeyEventHandler(handler);
  }

  @override
  Widget build(BuildContext context) {
    final assets = widget.assets;
    final asset = assets.isEmpty ? null : assets[_index];
    return Focus(
      autofocus: true,
      onKeyEvent: _onKey,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (_) => _close(),
        child: Semantics(
          label: 'Screensaver. Press any key to return.',
          child: Material(
            color: ZoraColors.canvas,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (asset == null)
                  const Center(child: ImmichLogo(size: 160))
                else
                  AnimatedSwitcher(
                    duration: ScreensaverScreen.crossfade,
                    switchInCurve: Curves.easeInOut,
                    switchOutCurve: Curves.easeInOut,
                    child: KenBurns(
                      key: ValueKey('${asset.id}-$_index'),
                      seed: _index,
                      duration: widget.interval + ScreensaverScreen.crossfade,
                      child: _photo(asset),
                    ),
                  ),
                // Lays the next photo out at the same size, unpainted, so it
                // is already decoded when its turn comes.
                if (assets.length > 1)
                  Offstage(child: _photo(assets[(_index + 1) % assets.length])),
                const _BottomScrim(),
                Positioned(
                  right: TvMetrics.safeHorizontal,
                  top: TvMetrics.safeVertical,
                  child: Text(
                    formatClock(widget.clock()),
                    style: ZoraType.displayLarge.copyWith(
                      color: ZoraColors.onMedia,
                      fontFeatures: ZoraType.figures,
                      shadows: _shadows,
                    ),
                  ),
                ),
                if (asset != null)
                  Positioned(
                    left: TvMetrics.safeHorizontal,
                    right: TvMetrics.safeHorizontal,
                    bottom: TvMetrics.safeVertical,
                    child: AnimatedSwitcher(
                      duration: ScreensaverScreen.crossfade,
                      layoutBuilder: (current, previous) => Stack(
                        alignment: Alignment.bottomLeft,
                        children: [...previous, ?current],
                      ),
                      child: _Caption(key: ValueKey(asset.id), asset: asset),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

const _shadows = [Shadow(color: Color(0x99000000), blurRadius: 12)];

class _BottomScrim extends StatelessWidget {
  const _BottomScrim();

  @override
  Widget build(BuildContext context) {
    return const Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      height: 200,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x00000000), ZoraColors.mediaScrim],
            ),
          ),
        ),
      ),
    );
  }
}

class _Caption extends StatelessWidget {
  const _Caption({super.key, required this.asset});

  final AssetSummary asset;

  @override
  Widget build(BuildContext context) {
    final place = placeLabel(asset);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          formatLongDate(asset.createdAt),
          style: ZoraType.h3.copyWith(
            color: ZoraColors.onMedia,
            shadows: _shadows,
          ),
        ),
        if (place != null)
          Padding(
            padding: const EdgeInsets.only(top: Space.s4),
            child: Text(
              place,
              style: ZoraType.bodyLarge.copyWith(
                color: ZoraColors.onMedia.withValues(alpha: 0.8),
                shadows: _shadows,
              ),
            ),
          ),
      ],
    );
  }
}

const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

@visibleForTesting
String formatLongDate(DateTime value) {
  final local = value.toLocal();
  return '${_months[local.month - 1]} ${local.day}, ${local.year}';
}

@visibleForTesting
String formatClock(DateTime value) {
  final hour = value.hour.toString().padLeft(2, '0');
  final minute = value.minute.toString().padLeft(2, '0');
  return '$hour:$minute';
}

/// "City, Country", or whichever part is known.
@visibleForTesting
String? placeLabel(AssetSummary asset) {
  final parts = [
    for (final part in [asset.city, asset.country])
      if (part != null && part.trim().isNotEmpty) part.trim(),
  ];
  return parts.isEmpty ? null : parts.join(', ');
}
