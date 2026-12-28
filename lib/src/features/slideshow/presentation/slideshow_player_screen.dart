import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/domain/entities/asset_summary.dart';
import '../../../core/domain/entities/immich_auth_method.dart';
import '../../../core/design_system/components/authenticated_asset_image.dart';
import '../../../core/design_system/components/ken_burns.dart';
import '../../../core/design_system/components/loading_skeleton.dart';
import '../../../core/tv/tv_focusable.dart';
import '../../remote_pairing/presentation/tv_remote_actions.dart';
import '../domain/slideshow_page_loader.dart';
import '../../../core/design_system/foundations/zora_colors.dart';
import '../../../core/design_system/foundations/zora_layout.dart';
import '../../../core/design_system/foundations/zora_typography.dart';
import '../../../core/design_system/components/zora_focus_frame.dart';

class SlideshowPlayerScreen extends StatefulWidget {
  const SlideshowPlayerScreen({
    super.key,
    required this.assets,
    required this.accessToken,
    this.authMethod = ImmichAuthMethod.password,
    required this.initialDurationSeconds,
    this.initialIndex = 0,
    this.shuffle = false,
    this.kenBurns = false,
    this.pageLoader,
    this.hasMorePages = false,
    this.prefetchThreshold = 5,
  });

  final List<AssetSummary> assets;
  final String accessToken;
  final ImmichAuthMethod authMethod;
  final int initialDurationSeconds;
  final int initialIndex;
  final bool shuffle;

  /// Slow pan and zoom on each photo.
  final bool kenBurns;
  final SlideshowPageLoader? pageLoader;
  final bool hasMorePages;
  final int prefetchThreshold;

  static Future<void> show(
    BuildContext context, {
    required List<AssetSummary> assets,
    required String accessToken,
    ImmichAuthMethod authMethod = ImmichAuthMethod.password,
    required int initialDurationSeconds,
    int initialIndex = 0,
    bool shuffle = false,
    bool kenBurns = false,
    SlideshowPageLoader? pageLoader,
    bool hasMorePages = false,
    int prefetchThreshold = 5,
  }) {
    return Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: true,
        pageBuilder: (context, animation, secondaryAnimation) =>
            SlideshowPlayerScreen(
              assets: assets,
              accessToken: accessToken,
              authMethod: authMethod,
              initialDurationSeconds: initialDurationSeconds,
              initialIndex: initialIndex,
              shuffle: shuffle,
              kenBurns: kenBurns,
              pageLoader: pageLoader,
              hasMorePages: hasMorePages,
              prefetchThreshold: prefetchThreshold,
            ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );
  }

  @override
  State<SlideshowPlayerScreen> createState() => _SlideshowPlayerScreenState();
}

class _SlideshowPlayerScreenState extends State<SlideshowPlayerScreen>
    implements RemotePlaybackTarget {
  late final List<AssetSummary> _assets;
  late bool _hasMore;
  bool _isLoadingMore = false;
  late int _durationSeconds;
  Timer? _advanceTimer;
  int _currentIndex = 0;
  bool _isPlaying = true;
  late final FocusNode _slideshowFocusNode;
  late final FocusNode _playPauseButtonFocusNode;
  late final FocusNode _closeButtonFocusNode;
  RemotePlaybackRegistry? _remotePlaybackRegistry;

  @override
  void initState() {
    super.initState();
    _remotePlaybackRegistry = maybeRemoteRepository<RemotePlaybackRegistry>(
      context,
    );
    _remotePlaybackRegistry?.register(this);
    _assets = List<AssetSummary>.from(widget.assets);
    if (widget.shuffle) {
      _assets.shuffle(Random(17));
    }
    _hasMore = widget.pageLoader != null && widget.hasMorePages;
    _durationSeconds = widget.initialDurationSeconds;
    _currentIndex = _resolveInitialIndex(widget.initialIndex);
    _slideshowFocusNode = FocusNode(debugLabel: 'slideshow-surface');
    _playPauseButtonFocusNode = FocusNode(debugLabel: 'slideshow-play');
    _closeButtonFocusNode = FocusNode(debugLabel: 'slideshow-close');
    _scheduleAdvance();
  }

  @override
  @override
  bool get isRemotePlaybackAvailable => true;

  @override
  bool get supportsSeek => false;

  @override
  void togglePlayback() => _togglePlayback();

  @override
  void seekBy(Duration delta) {}

  @override
  void dispose() {
    _remotePlaybackRegistry?.unregister(this);
    _advanceTimer?.cancel();
    _slideshowFocusNode.dispose();
    _playPauseButtonFocusNode.dispose();
    _closeButtonFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final asset = _assets[_currentIndex];

    return Shortcuts(
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.arrowLeft): _PreviousIntent(),
        SingleActivator(LogicalKeyboardKey.arrowRight): _NextIntent(),
        SingleActivator(LogicalKeyboardKey.arrowDown):
            _FocusSlideshowActionsIntent(),
        SingleActivator(LogicalKeyboardKey.arrowUp):
            _FocusSlideshowSurfaceIntent(),
        SingleActivator(LogicalKeyboardKey.space): _TogglePlaybackIntent(),
        SingleActivator(LogicalKeyboardKey.escape): DismissIntent(),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          _PreviousIntent: CallbackAction<_PreviousIntent>(
            onInvoke: (_) => _handlePrevious(),
          ),
          _NextIntent: CallbackAction<_NextIntent>(
            onInvoke: (_) => _handleNext(),
          ),
          _FocusSlideshowActionsIntent:
              CallbackAction<_FocusSlideshowActionsIntent>(
                onInvoke: (_) => _focusActionButtons(),
              ),
          _FocusSlideshowSurfaceIntent:
              CallbackAction<_FocusSlideshowSurfaceIntent>(
                onInvoke: (_) => _focusSlideshowSurface(),
              ),
          _TogglePlaybackIntent: CallbackAction<_TogglePlaybackIntent>(
            onInvoke: (_) => _togglePlayback(),
          ),
          DismissIntent: CallbackAction<DismissIntent>(
            onInvoke: (_) => Navigator.of(context).maybePop(),
          ),
        },
        child: Focus(
          focusNode: _slideshowFocusNode,
          autofocus: true,
          child: Scaffold(
            backgroundColor: ZoraColors.canvas,
            body: Stack(
              children: [
                Positioned.fill(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: Space.s40,
                        vertical: Space.s32,
                      ),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 420),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        child: KenBurns(
                          key: ValueKey(asset.id),
                          seed: _currentIndex,
                          enabled: widget.kenBurns && _isPlaying,
                          duration: Duration(
                            milliseconds: _durationSeconds * 1000 + 420,
                          ),
                          child: AuthenticatedAssetImage(
                            imageUrls: asset.displayUrls,
                            accessToken: widget.accessToken,
                            authMethod: widget.authMethod,
                            requiresAuth: asset.requiresAuth,
                            fit: BoxFit.contain,
                            heroTag: 'slideshow-${asset.id}',
                            placeholderIcon: Icons.photo_outlined,
                            filterQuality: FilterQuality.low,
                            loadingPlaceholder:
                                const _SlideshowLoadingPlaceholder(),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: TvMetrics.safeVertical + Space.s12,
                  left: 0,
                  right: 0,
                  child: Align(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: ZoraColors.mediaScrim,
                        borderRadius: BorderRadius.circular(Radii.pill),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: Space.s20,
                          vertical: Space.s8,
                        ),
                        child: Text(
                          _formatDate(asset.createdAt),
                          style: ZoraType.title.copyWith(
                            color: ZoraColors.onMedia,
                            fontFeatures: ZoraType.figures,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: Space.s32,
                  right: Space.s32,
                  bottom: TvMetrics.safeVertical + Space.s12,
                  child: Align(
                    child: SafeArea(
                      top: false,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _SlideshowActionButton(
                            width: 124,
                            icon: _isPlaying
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            label: _isPlaying ? 'Pause' : 'Play',
                            focusNode: _playPauseButtonFocusNode,
                            onPressed: _togglePlayback,
                          ),
                          const SizedBox(width: Space.s12),
                          _SlideshowActionButton(
                            width: 124,
                            icon: Icons.close_rounded,
                            label: 'Close',
                            focusNode: _closeButtonFocusNode,
                            onPressed: () => Navigator.of(context).maybePop(),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Object? _handlePrevious() {
    if (_closeButtonFocusNode.hasFocus) {
      _playPauseButtonFocusNode.requestFocus();
      return null;
    }

    if (_playPauseButtonFocusNode.hasFocus) {
      return null;
    }

    _moveTo(_currentIndex - 1);
    return null;
  }

  Object? _handleNext() {
    if (_playPauseButtonFocusNode.hasFocus) {
      _closeButtonFocusNode.requestFocus();
      return null;
    }

    if (_closeButtonFocusNode.hasFocus) {
      return null;
    }

    _moveTo(_currentIndex + 1);
    return null;
  }

  Object? _focusActionButtons() {
    if (_playPauseButtonFocusNode.hasFocus || _closeButtonFocusNode.hasFocus) {
      return null;
    }

    _playPauseButtonFocusNode.requestFocus();
    return null;
  }

  Object? _focusSlideshowSurface() {
    if (_playPauseButtonFocusNode.hasFocus || _closeButtonFocusNode.hasFocus) {
      _slideshowFocusNode.requestFocus();
    }
    return null;
  }

  Future<void> _moveTo(int index) async {
    if (_assets.isEmpty) {
      return;
    }

    var target = index;
    while (target >= _assets.length && _hasMore) {
      if (!await _loadMore()) {
        break;
      }
    }

    // Only wrap around once the source has no more pages to offer.
    if (target >= _assets.length) {
      target = 0;
    }

    if (mounted) {
      setState(() => _currentIndex = target);
    }
    _scheduleAdvance();
    _maybePrefetch();
  }

  Future<bool> _loadMore() async {
    final loader = widget.pageLoader;
    if (_isLoadingMore || loader == null || !_hasMore) {
      return false;
    }

    _isLoadingMore = true;
    try {
      final page = await loader();
      final existingIds = _assets.map((asset) => asset.id).toSet();
      final fresh = page.items
          .where((asset) => !existingIds.contains(asset.id))
          .toList();
      if (widget.shuffle && fresh.isNotEmpty) {
        fresh.shuffle(Random());
      }
      _assets.addAll(fresh);
      _hasMore = page.hasMore && page.items.isNotEmpty;
      return fresh.isNotEmpty;
    } catch (_) {
      return false;
    } finally {
      _isLoadingMore = false;
    }
  }

  void _maybePrefetch() {
    if (!_hasMore || _isLoadingMore || widget.pageLoader == null) {
      return;
    }
    if (_assets.length - _currentIndex <= widget.prefetchThreshold) {
      unawaited(_loadMore());
    }
  }

  void _togglePlayback() {
    setState(() {
      _isPlaying = !_isPlaying;
    });

    if (_isPlaying) {
      _scheduleAdvance();
    } else {
      _advanceTimer?.cancel();
    }
  }

  void _scheduleAdvance() {
    _advanceTimer?.cancel();
    if (!_isPlaying || (_assets.length < 2 && !_hasMore)) {
      return;
    }

    _advanceTimer = Timer(Duration(seconds: _durationSeconds), () {
      if (!mounted) {
        return;
      }
      unawaited(_moveTo(_currentIndex + 1));
    });
  }

  int _resolveInitialIndex(int index) {
    if (_assets.isEmpty) {
      return 0;
    }

    if (index < 0) {
      return 0;
    }

    if (index >= _assets.length) {
      return _assets.length - 1;
    }

    return index;
  }

  String _formatDate(DateTime value) {
    final year = value.year.toString().padLeft(4, '0');
    final month = value.month.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }
}

class _SlideshowLoadingPlaceholder extends StatelessWidget {
  const _SlideshowLoadingPlaceholder();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ColoredBox(
      color: ZoraColors.media,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.photo_outlined,
              color: ZoraColors.text.withValues(alpha: 0.92),
              size: 44,
            ),
            const SizedBox(height: Space.s16),
            Text(
              'Loading photo',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                color: ZoraColors.text,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: Space.s12),
            const LoadingSkeleton(
              width: 136,
              height: 8,
              borderRadius: 999,
              baseColor: ZoraColors.surface,
              highlightColor: ZoraColors.surfaceStrong,
            ),
          ],
        ),
      ),
    );
  }
}

class _SlideshowActionButton extends StatefulWidget {
  const _SlideshowActionButton({
    required this.width,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.focusNode,
  });

  final double width;
  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final FocusNode? focusNode;

  @override
  State<_SlideshowActionButton> createState() => _SlideshowActionButtonState();
}

class _SlideshowActionButtonState extends State<_SlideshowActionButton> {
  @override
  Widget build(BuildContext context) {
    // A minimum width keeps the pair even; longer labels may grow it.
    return ConstrainedBox(
      constraints: BoxConstraints(minWidth: widget.width),
      child: TvFocusable(
        focusNode: widget.focusNode,
        onPressed: widget.onPressed,
        builder: (context, focusState) {
          final focused = focusState.isActive;
          // Over media: a scrim fill at rest, the inverted white fill on focus.
          final colors = focused
              ? ZoraControlColors.resolve(focused: true)
              : const ZoraControlColors(
                  fill: ZoraColors.mediaScrim,
                  ink: ZoraColors.onMedia,
                  border: ZoraColors.transparent,
                );
          return ZoraControlSurface(
            colors: colors,
            focused: focused,
            radius: Radii.pill,
            height: TvMetrics.controlHeight,
            padding: const EdgeInsets.symmetric(horizontal: Space.s20),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(widget.icon, size: TvMetrics.iconSize, color: colors.ink),
                const SizedBox(width: Space.s8),
                Text(
                  widget.label,
                  style: ZoraType.control.copyWith(color: colors.ink),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _PreviousIntent extends Intent {
  const _PreviousIntent();
}

class _NextIntent extends Intent {
  const _NextIntent();
}

class _TogglePlaybackIntent extends Intent {
  const _TogglePlaybackIntent();
}

class _FocusSlideshowActionsIntent extends Intent {
  const _FocusSlideshowActionsIntent();
}

class _FocusSlideshowSurfaceIntent extends Intent {
  const _FocusSlideshowSurfaceIntent();
}
