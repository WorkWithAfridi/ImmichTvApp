import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:video_player/video_player.dart';

import '../../../core/domain/entities/asset_detail.dart';
import '../../../core/domain/entities/authenticated_session.dart';
import '../../../core/domain/entities/asset_summary.dart';
import '../../../core/domain/entities/immich_auth_method.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/network/immich_headers.dart';
import '../../../platform/auth/browser_session_bridge.dart';
import '../../../core/domain/repositories/asset_detail_repository.dart';
import '../../../core/domain/repositories/asset_image_repository.dart';
import '../../../core/domain/repositories/hls_session_repository.dart';
import '../../../platform/media/web_authenticated_video_cache.dart';
import '../../../core/design_system/components/authenticated_asset_image.dart';
import '../../../core/design_system/components/rebuild_tracker.dart';
import '../../../core/tv/tv_focusable.dart';
import '../../remote_pairing/presentation/tv_remote_actions.dart';
import '../../slideshow/domain/slideshow_page_loader.dart';
import '../../slideshow/presentation/slideshow_player_screen.dart';
import 'view_models/asset_viewer_view_model.dart';
import '../domain/hdr_playback_preference.dart';
import '../domain/video_playback_policy.dart';
import '../domain/wallpaper_clock_policy.dart';
import '../../../core/design_system/foundations/zora_colors.dart';
import '../../../core/design_system/foundations/zora_layout.dart';
import '../../../core/design_system/foundations/zora_typography.dart';
import '../../../core/design_system/components/zora_focus_frame.dart';
import '../../../core/design_system/components/zora_buttons.dart';

part 'asset_viewer_config_dialog.part.dart';
part 'asset_viewer_controls.part.dart';
part 'asset_viewer_info.part.dart';
part 'asset_viewer_media.part.dart';

class AssetViewerScreen extends StatelessWidget {
  const AssetViewerScreen({
    super.key,
    required this.assets,
    required this.initialIndex,
    required this.accessToken,
    this.authMethod = ImmichAuthMethod.password,
    this.hdrPlaybackPreference = const HdrPlaybackPreference(),
    this.hlsSessionRepository,
    this.slideshowPageLoader,
    this.hasMoreSlideshowPages = false,
    this.assetDetailRepository,
    this.session,
  });

  final List<AssetSummary> assets;
  final int initialIndex;
  final String accessToken;
  final ImmichAuthMethod authMethod;
  final HdrPlaybackPreference hdrPlaybackPreference;
  final HlsSessionRepository? hlsSessionRepository;
  final SlideshowPageLoader? slideshowPageLoader;
  final bool hasMoreSlideshowPages;
  final AssetDetailRepository? assetDetailRepository;
  final AuthenticatedSession? session;

  static Future<void> show(
    BuildContext context, {
    required List<AssetSummary> assets,
    required int initialIndex,
    required String accessToken,
    ImmichAuthMethod authMethod = ImmichAuthMethod.password,
    HdrPlaybackPreference hdrPlaybackPreference = const HdrPlaybackPreference(),
    HlsSessionRepository? hlsSessionRepository,
    SlideshowPageLoader? slideshowPageLoader,
    bool hasMoreSlideshowPages = false,
    AssetDetailRepository? assetDetailRepository,
    AuthenticatedSession? session,
  }) {
    return Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: true,
        pageBuilder: (context, animation, secondaryAnimation) =>
            AssetViewerScreen(
              assets: assets,
              initialIndex: initialIndex,
              accessToken: accessToken,
              authMethod: authMethod,
              hdrPlaybackPreference: hdrPlaybackPreference,
              hlsSessionRepository: hlsSessionRepository,
              slideshowPageLoader: slideshowPageLoader,
              hasMoreSlideshowPages: hasMoreSlideshowPages,
              assetDetailRepository: assetDetailRepository,
              session: session,
            ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final curvedAnimation = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
          final scaleAnimation = Tween<double>(
            begin: 0.985,
            end: 1,
          ).animate(curvedAnimation);
          return FadeTransition(
            opacity: curvedAnimation,
            child: ScaleTransition(scale: scaleAnimation, child: child),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          AssetViewerViewModel(assets: assets, initialIndex: initialIndex),
      child: _AssetViewerView(
        accessToken: accessToken,
        authMethod: authMethod,
        hdrPlaybackPreference: hdrPlaybackPreference,
        hlsSessionRepository: hlsSessionRepository,
        slideshowPageLoader: slideshowPageLoader,
        hasMoreSlideshowPages: hasMoreSlideshowPages,
        assetDetailRepository: assetDetailRepository,
        session: session,
      ),
    );
  }
}

class _AssetViewerView extends StatefulWidget {
  const _AssetViewerView({
    required this.accessToken,
    required this.authMethod,
    required this.hdrPlaybackPreference,
    this.hlsSessionRepository,
    this.slideshowPageLoader,
    this.hasMoreSlideshowPages = false,
    this.assetDetailRepository,
    this.session,
  });

  final String accessToken;
  final ImmichAuthMethod authMethod;
  final HdrPlaybackPreference hdrPlaybackPreference;
  final HlsSessionRepository? hlsSessionRepository;
  final SlideshowPageLoader? slideshowPageLoader;
  final bool hasMoreSlideshowPages;
  final AssetDetailRepository? assetDetailRepository;
  final AuthenticatedSession? session;

  @override
  State<_AssetViewerView> createState() => _AssetViewerViewState();
}

class _ViewerVideoScrubberHandle {
  const _ViewerVideoScrubberHandle({
    required this.togglePlayback,
    required this.activate,
    required this.reset,
    required this.toggleLooping,
    required this.toggleMute,
    required this.isAvailable,
    required this.isPlaying,
    required this.isScrubModeActive,
    required this.isLooping,
    required this.muted,
  });

  final VoidCallback togglePlayback;
  final VoidCallback activate;
  final VoidCallback reset;
  final VoidCallback toggleLooping;
  final VoidCallback toggleMute;
  final bool Function() isAvailable;
  final bool Function() isPlaying;
  final bool Function() isScrubModeActive;
  final bool Function() isLooping;
  final ValueNotifier<bool> muted;
}

class _AssetViewerViewState extends State<_AssetViewerView> {
  static const _wallpaperClockDebugDelay = Duration(seconds: 10);
  static const _wallpaperClockReleaseDelay = Duration(minutes: 2);
  static const _slideshowDurationOptions = <int>[
    2,
    3,
    5,
    8,
    12,
    20,
    30,
    45,
    60,
  ];
  late final PageController _pageController;
  late final FocusNode _viewerFocusNode;
  late final FocusNode _slideshowButtonFocusNode;
  late final FocusNode _videoPlayPauseButtonFocusNode;
  late final FocusNode _videoMuteButtonFocusNode;
  late final FocusNode _videoScrubberButtonFocusNode;
  late final FocusNode _videoResetButtonFocusNode;
  late final FocusNode _videoLoopButtonFocusNode;
  late final FocusNode _videoHdrButtonFocusNode;
  late final FocusNode _imageFitButtonFocusNode;
  late final FocusNode _wallpaperButtonFocusNode;
  late final FocusNode _closeButtonFocusNode;
  Timer? _wallpaperClockTimer;
  Timer? _wallpaperClockTicker;
  bool _showChrome = true;
  bool _showWallpaperClock = false;
  bool _wallpaperModeActive = false;
  DateTime _wallpaperClockNow = DateTime.now();
  DateTime? _wallpaperModeActivatedAt;
  _ViewerVideoScrubberHandle? _activeVideoScrubberHandle;
  bool? _hdrPlaybackEnabled;
  bool _infoVisible = false;
  bool _isLoadingDetail = false;
  AssetDetail? _detail;
  String? _detailAssetId;
  final FocusNode _infoCloseFocusNode = FocusNode(
    debugLabel: 'viewer-info-close',
  );
  bool _videoMuted = false;
  int _slideshowDuration = 5;

  @override
  void initState() {
    super.initState();
    final initialIndex = context
        .read<AssetViewerViewModel>()
        .state
        .currentIndex;
    _pageController = PageController(initialPage: initialIndex);
    _viewerFocusNode = FocusNode(debugLabel: 'viewer-surface');
    _slideshowButtonFocusNode = FocusNode(debugLabel: 'viewer-slideshow');
    _videoPlayPauseButtonFocusNode = FocusNode(
      debugLabel: 'viewer-video-play-pause',
    );
    _videoMuteButtonFocusNode = FocusNode(debugLabel: 'viewer-video-mute');
    _videoScrubberButtonFocusNode = FocusNode(
      debugLabel: 'viewer-video-scrubber',
    );
    _videoResetButtonFocusNode = FocusNode(debugLabel: 'viewer-video-reset');
    _videoLoopButtonFocusNode = FocusNode(debugLabel: 'viewer-video-loop');
    _videoHdrButtonFocusNode = FocusNode(debugLabel: 'viewer-video-hdr');
    _imageFitButtonFocusNode = FocusNode(debugLabel: 'viewer-image-fit');
    _wallpaperButtonFocusNode = FocusNode(debugLabel: 'viewer-wallpaper');
    _closeButtonFocusNode = FocusNode(debugLabel: 'viewer-close');
    _viewerFocusNode.addListener(_handleFocusChange);
    _slideshowButtonFocusNode.addListener(_handleFocusChange);
    _videoPlayPauseButtonFocusNode.addListener(_handleFocusChange);
    _videoMuteButtonFocusNode.addListener(_handleFocusChange);
    _videoScrubberButtonFocusNode.addListener(_handleFocusChange);
    _videoResetButtonFocusNode.addListener(_handleFocusChange);
    _videoLoopButtonFocusNode.addListener(_handleFocusChange);
    _videoHdrButtonFocusNode.addListener(_handleFocusChange);
    _imageFitButtonFocusNode.addListener(_handleFocusChange);
    _wallpaperButtonFocusNode.addListener(_handleFocusChange);
    _closeButtonFocusNode.addListener(_handleFocusChange);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _registerInteraction();
      _prefetchNearbyViewerImages(context.read<AssetViewerViewModel>().state);
    });
    unawaited(_loadHdrPlaybackPreference());
  }

  @override
  void dispose() {
    _wallpaperClockTimer?.cancel();
    _wallpaperClockTicker?.cancel();
    _viewerFocusNode.removeListener(_handleFocusChange);
    _slideshowButtonFocusNode.removeListener(_handleFocusChange);
    _videoPlayPauseButtonFocusNode.removeListener(_handleFocusChange);
    _videoMuteButtonFocusNode.removeListener(_handleFocusChange);
    _videoScrubberButtonFocusNode.removeListener(_handleFocusChange);
    _videoResetButtonFocusNode.removeListener(_handleFocusChange);
    _videoLoopButtonFocusNode.removeListener(_handleFocusChange);
    _videoHdrButtonFocusNode.removeListener(_handleFocusChange);
    _imageFitButtonFocusNode.removeListener(_handleFocusChange);
    _wallpaperButtonFocusNode.removeListener(_handleFocusChange);
    _closeButtonFocusNode.removeListener(_handleFocusChange);
    _pageController.dispose();
    _viewerFocusNode.dispose();
    _slideshowButtonFocusNode.dispose();
    _videoPlayPauseButtonFocusNode.dispose();
    _videoMuteButtonFocusNode.dispose();
    _videoScrubberButtonFocusNode.dispose();
    _videoResetButtonFocusNode.dispose();
    _videoLoopButtonFocusNode.dispose();
    _videoHdrButtonFocusNode.dispose();
    _imageFitButtonFocusNode.dispose();
    _wallpaperButtonFocusNode.dispose();
    _closeButtonFocusNode.dispose();
    _infoCloseFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AssetViewerViewModel, AssetViewerState>(
      builder: (context, state) {
        final slideshowEnabled = state.assets.any((asset) => !asset.isVideo);
        final currentAssetIsVideo = state.currentAsset.isVideo;
        final scrubberEnabled = currentAssetIsVideo;
        final activeVideoHandle = _activeVideoScrubberHandle;
        final isVideoPlaying = activeVideoHandle?.isPlaying() ?? false;
        final loopEnabled = activeVideoHandle?.isLooping() ?? true;
        final imageFitEnabled = !state.currentAsset.isVideo;
        final wallpaperEnabled = !state.currentAsset.isVideo;
        final showWallpaperOverlay =
            _wallpaperModeActive && !state.currentAsset.isVideo;

        return Shortcuts(
          shortcuts: <ShortcutActivator, Intent>{
            SingleActivator(LogicalKeyboardKey.arrowLeft): _PreviousIntent(),
            SingleActivator(LogicalKeyboardKey.arrowRight): _NextIntent(),
            SingleActivator(LogicalKeyboardKey.arrowDown):
                _FocusActionsIntent(),
            SingleActivator(LogicalKeyboardKey.arrowUp): _FocusViewerIntent(),
            if (widget.assetDetailRepository != null)
              SingleActivator(LogicalKeyboardKey.keyI): _ToggleInfoIntent(),
            SingleActivator(LogicalKeyboardKey.escape): DismissIntent(),
          },
          child: Actions(
            actions: <Type, Action<Intent>>{
              _PreviousIntent: CallbackAction<_PreviousIntent>(
                onInvoke: (_) => _handlePrevious(state),
              ),
              _NextIntent: CallbackAction<_NextIntent>(
                onInvoke: (_) => _handleNext(state, slideshowEnabled),
              ),
              _FocusActionsIntent: CallbackAction<_FocusActionsIntent>(
                onInvoke: (_) => _focusActionButtons(slideshowEnabled),
              ),
              _FocusViewerIntent: CallbackAction<_FocusViewerIntent>(
                onInvoke: (_) => _focusViewerSurface(),
              ),
              _ToggleInfoIntent: CallbackAction<_ToggleInfoIntent>(
                onInvoke: (_) {
                  _toggleInfo();
                  return null;
                },
              ),
              DismissIntent: CallbackAction<DismissIntent>(
                onInvoke: (_) {
                  _registerInteraction();
                  return Navigator.of(context).maybePop();
                },
              ),
            },
            child: Focus(
              focusNode: _viewerFocusNode,
              autofocus: true,
              onKeyEvent: (_, event) {
                _registerInteraction();
                return KeyEventResult.ignored;
              },
              child: Scaffold(
                backgroundColor: ZoraColors.canvas,
                body: Listener(
                  behavior: HitTestBehavior.translucent,
                  onPointerDown: (_) => _registerInteraction(),
                  onPointerMove: (_) => _registerInteraction(),
                  onPointerSignal: (_) => _registerInteraction(),
                  child: Stack(
                    children: [
                      PageView.builder(
                        controller: _pageController,
                        itemCount: state.assets.length,
                        onPageChanged: (index) {
                          _registerInteraction();
                          setState(() => _videoMuted = false);
                          context.read<AssetViewerViewModel>().jumpTo(index);
                          _scheduleWallpaperClock();
                        },
                        itemBuilder: (context, index) {
                          final asset = state.assets[index];
                          return _ViewerPage(
                            asset: asset,
                            accessToken: widget.accessToken,
                            authMethod: widget.authMethod,
                            fitMode: state.imageFitMode,
                            hdrPlaybackEnabled: _hdrPlaybackEnabled,
                            hlsSessionRepository: widget.hlsSessionRepository,
                            onRegisterVideoScrubberHandle:
                                index == state.currentIndex
                                ? _registerVideoScrubberHandle
                                : null,
                            onVideoScrubberModeChanged:
                                index == state.currentIndex
                                ? _handleVideoScrubberModeChanged
                                : null,
                          );
                        },
                      ),
                      Positioned.fill(
                        child: IgnorePointer(
                          child: AnimatedOpacity(
                            opacity: showWallpaperOverlay ? 1 : 0,
                            duration: const Duration(milliseconds: 180),
                            child: ColoredBox(
                              color: ZoraColors.media.withValues(alpha: 0.3),
                            ),
                          ),
                        ),
                      ),
                      if (_infoVisible)
                        _AssetInfoPanel(
                          detail: _detail,
                          isLoading: _isLoadingDetail,
                          closeFocusNode: _infoCloseFocusNode,
                          onClose: _toggleInfo,
                        ),
                      Positioned(
                        top: 0,
                        bottom: 0,
                        left: Space.s16,
                        child: _ChromeVisibility(
                          visible: _showChrome,
                          child: _ViewerArrow(
                            icon: Icons.chevron_left,
                            enabled: state.hasPrevious,
                            onPressed: () {
                              _registerInteraction();
                              _moveTo(state.currentIndex - 1);
                            },
                          ),
                        ),
                      ),
                      Positioned(
                        top: 0,
                        bottom: 0,
                        right: Space.s16,
                        child: _ChromeVisibility(
                          visible: _showChrome,
                          child: _ViewerArrow(
                            icon: Icons.chevron_right,
                            enabled: state.hasNext,
                            onPressed: () {
                              _registerInteraction();
                              _moveTo(state.currentIndex + 1);
                            },
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: TvMetrics.safeVertical,
                        right: 0,
                        left: 0,
                        child: _ChromeVisibility(
                          visible: _showChrome,
                          child: Align(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (currentAssetIsVideo)
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      _ViewerIconActionButton(
                                        icon: isVideoPlaying
                                            ? Icons.pause_rounded
                                            : Icons.play_arrow_rounded,
                                        enabled: scrubberEnabled,
                                        focusNode:
                                            _videoPlayPauseButtonFocusNode,
                                        onFocusChange: (_) =>
                                            _registerInteraction(),
                                        onPressed: () {
                                          _registerInteraction();
                                          _activeVideoScrubberHandle
                                              ?.togglePlayback();
                                        },
                                      ),
                                      const SizedBox(width: Space.s12),
                                      _ViewerIconActionButton(
                                        icon: _videoMuted
                                            ? Icons.volume_off_rounded
                                            : Icons.volume_up_rounded,
                                        enabled: scrubberEnabled,
                                        focusNode: _videoMuteButtonFocusNode,
                                        onFocusChange: (_) =>
                                            _registerInteraction(),
                                        onPressed: () {
                                          _registerInteraction();
                                          setState(
                                            () => _videoMuted = !_videoMuted,
                                          );
                                          _activeVideoScrubberHandle
                                              ?.toggleMute();
                                        },
                                      ),
                                      const SizedBox(width: Space.s12),
                                      _ViewerIconActionButton(
                                        icon: Icons.video_settings_rounded,
                                        enabled: scrubberEnabled,
                                        focusNode:
                                            _videoScrubberButtonFocusNode,
                                        onFocusChange: (_) =>
                                            _registerInteraction(),
                                        onPressed: () {
                                          _registerInteraction();
                                          _activeVideoScrubberHandle
                                              ?.activate();
                                        },
                                      ),
                                      const SizedBox(width: Space.s12),
                                      _ViewerIconActionButton(
                                        icon: Icons.restart_alt_rounded,
                                        enabled: scrubberEnabled,
                                        focusNode: _videoResetButtonFocusNode,
                                        onFocusChange: (_) =>
                                            _registerInteraction(),
                                        onPressed: () {
                                          _registerInteraction();
                                          _activeVideoScrubberHandle?.reset();
                                        },
                                      ),
                                      const SizedBox(width: Space.s12),
                                      _ViewerIconActionButton(
                                        icon: loopEnabled
                                            ? Icons.repeat_one_rounded
                                            : Icons.repeat_rounded,
                                        enabled: scrubberEnabled,
                                        focusNode: _videoLoopButtonFocusNode,
                                        onFocusChange: (_) =>
                                            _registerInteraction(),
                                        onPressed: () {
                                          _registerInteraction();
                                          _activeVideoScrubberHandle
                                              ?.toggleLooping();
                                        },
                                      ),
                                      const SizedBox(width: Space.s12),
                                      _ViewerIconActionButton(
                                        label: 'HDR',
                                        crossedOut: _hdrPlaybackEnabled != true,
                                        enabled: _hdrPlaybackEnabled != null,
                                        selected: _hdrPlaybackEnabled == true,
                                        semanticsLabel:
                                            _hdrPlaybackEnabled == true
                                            ? 'Disable HDR playback'
                                            : 'Enable HDR playback',
                                        focusNode: _videoHdrButtonFocusNode,
                                        onFocusChange: (_) =>
                                            _registerInteraction(),
                                        onPressed: _toggleHdrPlayback,
                                      ),
                                    ],
                                  )
                                else
                                  _ViewerIconActionButton(
                                    icon: Icons.slideshow_rounded,
                                    enabled: slideshowEnabled,
                                    focusNode: _slideshowButtonFocusNode,
                                    onFocusChange: (_) =>
                                        _registerInteraction(),
                                    onPressed: () {
                                      _registerInteraction();
                                      _startSlideshow(state);
                                    },
                                  ),
                                if (imageFitEnabled) ...[
                                  const SizedBox(width: Space.s12),
                                  _ViewerIconActionButton(
                                    icon: _imageFitIcon(state.imageFitMode),
                                    focusNode: _imageFitButtonFocusNode,
                                    onFocusChange: (_) =>
                                        _registerInteraction(),
                                    onPressed: () {
                                      _registerInteraction();
                                      context
                                          .read<AssetViewerViewModel>()
                                          .toggleImageFitMode();
                                    },
                                  ),
                                ],
                                if (wallpaperEnabled) ...[
                                  const SizedBox(width: Space.s12),
                                  _ViewerIconActionButton(
                                    icon: Icons.wallpaper_rounded,
                                    focusNode: _wallpaperButtonFocusNode,
                                    onFocusChange: (_) =>
                                        _registerInteraction(),
                                    onPressed: () {
                                      _activateWallpaperMode();
                                    },
                                  ),
                                ],
                                const SizedBox(width: Space.s12),
                                _ViewerIconActionButton(
                                  icon: Icons.close_rounded,
                                  focusNode: _closeButtonFocusNode,
                                  onFocusChange: (_) => _registerInteraction(),
                                  onPressed: () {
                                    _registerInteraction();
                                    Navigator.of(context).maybePop();
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        // Drift is +/- its maximum; offset by that so the clock
                        // never leaves the TV safe area.
                        left:
                            TvMetrics.safeHorizontal +
                            WallpaperClockPolicy.maxHorizontalDrift +
                            WallpaperClockPolicy.drift(_wallpaperClockNow).dx,
                        bottom:
                            TvMetrics.safeVertical +
                            WallpaperClockPolicy.maxVerticalDrift +
                            WallpaperClockPolicy.drift(_wallpaperClockNow).dy,
                        child: _ChromeVisibility(
                          visible: _showWallpaperClock,
                          child: _ViewerWallpaperClock(now: _wallpaperClockNow),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _toggleInfo() {
    setState(() => _infoVisible = !_infoVisible);
    if (_infoVisible) {
      unawaited(_loadDetail());
    }
  }

  Future<void> _loadDetail() async {
    final repository = widget.assetDetailRepository;
    final session = widget.session;
    if (repository == null || session == null) {
      return;
    }
    final asset = context.read<AssetViewerViewModel>().state.currentAsset;
    if (_detailAssetId == asset.id && !_isLoadingDetail) {
      return;
    }

    setState(() {
      _isLoadingDetail = true;
      _detail = null;
    });
    final detail = await repository.fetchDetail(session, asset.id);
    if (!mounted) {
      return;
    }
    setState(() {
      _isLoadingDetail = false;
      _detail = detail;
      _detailAssetId = asset.id;
    });
  }

  Future<void> _startSlideshow(AssetViewerState state) async {
    final slideshowAssets = state.assets
        .where((asset) => !asset.isVideo)
        .toList(growable: false);
    if (slideshowAssets.isEmpty) {
      return;
    }

    final durationSeconds = await showDialog<int>(
      context: context,
      builder: (dialogContext) => _SlideshowConfigDialog(
        durationOptions: _slideshowDurationOptions,
        photoCount: slideshowAssets.length,
        currentAssetIsVideo: state.currentAsset.isVideo,
        totalAssetCount: state.assets.length,
        initialDurationSeconds: _slideshowDuration,
      ),
    );

    if (!mounted || durationSeconds == null) {
      return;
    }
    _slideshowDuration = durationSeconds;

    final initialSlideshowIndex = slideshowAssets.indexWhere(
      (asset) => asset.id == state.currentAsset.id,
    );

    await SlideshowPlayerScreen.show(
      context,
      assets: slideshowAssets,
      accessToken: widget.accessToken,
      authMethod: widget.authMethod,
      initialDurationSeconds: durationSeconds,
      initialIndex: initialSlideshowIndex >= 0 ? initialSlideshowIndex : 0,
      pageLoader: widget.slideshowPageLoader,
      hasMorePages: widget.hasMoreSlideshowPages,
    );
  }

  Object? _handlePrevious(AssetViewerState state) {
    _registerInteraction();
    if (_activeVideoScrubberHandle?.isScrubModeActive() ?? false) {
      return null;
    }

    if (_closeButtonFocusNode.hasFocus) {
      if (state.currentAsset.isVideo &&
          _videoHdrButtonFocusNode.canRequestFocus) {
        _videoHdrButtonFocusNode.requestFocus();
      } else if (_wallpaperButtonFocusNode.canRequestFocus &&
          !state.currentAsset.isVideo) {
        _wallpaperButtonFocusNode.requestFocus();
      } else if (_imageFitButtonFocusNode.canRequestFocus &&
          !state.currentAsset.isVideo) {
        _imageFitButtonFocusNode.requestFocus();
      } else if (state.currentAsset.isVideo) {
        _videoPlayPauseButtonFocusNode.requestFocus();
      } else {
        _slideshowButtonFocusNode.requestFocus();
      }
      return null;
    }

    if (_wallpaperButtonFocusNode.hasFocus) {
      if (_imageFitButtonFocusNode.canRequestFocus &&
          !state.currentAsset.isVideo) {
        _imageFitButtonFocusNode.requestFocus();
      } else {
        _slideshowButtonFocusNode.requestFocus();
      }
      return null;
    }

    if (_imageFitButtonFocusNode.hasFocus) {
      _slideshowButtonFocusNode.requestFocus();
      return null;
    }

    if (_videoPlayPauseButtonFocusNode.hasFocus) {
      return null;
    }

    if (_videoMuteButtonFocusNode.hasFocus) {
      _videoPlayPauseButtonFocusNode.requestFocus();
      return null;
    }

    if (_videoScrubberButtonFocusNode.hasFocus) {
      _videoMuteButtonFocusNode.requestFocus();
      return null;
    }

    if (_videoResetButtonFocusNode.hasFocus) {
      _videoScrubberButtonFocusNode.requestFocus();
      return null;
    }

    if (_videoLoopButtonFocusNode.hasFocus) {
      _videoResetButtonFocusNode.requestFocus();
      return null;
    }

    if (_videoHdrButtonFocusNode.hasFocus) {
      _videoLoopButtonFocusNode.requestFocus();
      return null;
    }

    if (_slideshowButtonFocusNode.hasFocus) {
      return null;
    }

    _moveTo(state.currentIndex - 1);
    return null;
  }

  Object? _handleNext(AssetViewerState state, bool slideshowEnabled) {
    _registerInteraction();
    if (_activeVideoScrubberHandle?.isScrubModeActive() ?? false) {
      return null;
    }

    if (_slideshowButtonFocusNode.hasFocus) {
      if (_imageFitButtonFocusNode.canRequestFocus &&
          !state.currentAsset.isVideo) {
        _imageFitButtonFocusNode.requestFocus();
      } else if (!state.currentAsset.isVideo) {
        _wallpaperButtonFocusNode.requestFocus();
      } else {
        _closeButtonFocusNode.requestFocus();
      }
      return null;
    }

    if (_videoPlayPauseButtonFocusNode.hasFocus) {
      _videoMuteButtonFocusNode.requestFocus();
      return null;
    }

    if (_videoMuteButtonFocusNode.hasFocus) {
      _videoScrubberButtonFocusNode.requestFocus();
      return null;
    }

    if (_videoScrubberButtonFocusNode.hasFocus) {
      _videoResetButtonFocusNode.requestFocus();
      return null;
    }

    if (_videoResetButtonFocusNode.hasFocus) {
      _videoLoopButtonFocusNode.requestFocus();
      return null;
    }

    if (_videoLoopButtonFocusNode.hasFocus) {
      _videoHdrButtonFocusNode.requestFocus();
      return null;
    }

    if (_videoHdrButtonFocusNode.hasFocus) {
      _closeButtonFocusNode.requestFocus();
      return null;
    }

    if (_imageFitButtonFocusNode.hasFocus) {
      if (!state.currentAsset.isVideo) {
        _wallpaperButtonFocusNode.requestFocus();
      } else {
        _closeButtonFocusNode.requestFocus();
      }
      return null;
    }

    if (_wallpaperButtonFocusNode.hasFocus) {
      _closeButtonFocusNode.requestFocus();
      return null;
    }

    if (_closeButtonFocusNode.hasFocus) {
      return null;
    }

    if (!slideshowEnabled && _viewerFocusNode.hasFocus) {
      _closeButtonFocusNode.requestFocus();
      return null;
    }

    _moveTo(state.currentIndex + 1);
    return null;
  }

  Object? _focusActionButtons(bool slideshowEnabled) {
    _registerInteraction();
    if (_activeVideoScrubberHandle?.isScrubModeActive() ?? false) {
      return null;
    }

    if (_slideshowButtonFocusNode.hasFocus ||
        _videoPlayPauseButtonFocusNode.hasFocus ||
        _videoMuteButtonFocusNode.hasFocus ||
        _videoScrubberButtonFocusNode.hasFocus ||
        _videoResetButtonFocusNode.hasFocus ||
        _videoLoopButtonFocusNode.hasFocus ||
        _videoHdrButtonFocusNode.hasFocus ||
        _imageFitButtonFocusNode.hasFocus ||
        _wallpaperButtonFocusNode.hasFocus ||
        _closeButtonFocusNode.hasFocus) {
      return null;
    }

    if (context.read<AssetViewerViewModel>().state.currentAsset.isVideo) {
      _videoPlayPauseButtonFocusNode.requestFocus();
    } else if (slideshowEnabled) {
      _slideshowButtonFocusNode.requestFocus();
    } else {
      _closeButtonFocusNode.requestFocus();
    }
    return null;
  }

  Object? _focusViewerSurface() {
    _registerInteraction();
    if (_activeVideoScrubberHandle?.isScrubModeActive() ?? false) {
      return null;
    }

    if (_slideshowButtonFocusNode.hasFocus ||
        _videoPlayPauseButtonFocusNode.hasFocus ||
        _videoMuteButtonFocusNode.hasFocus ||
        _videoScrubberButtonFocusNode.hasFocus ||
        _videoResetButtonFocusNode.hasFocus ||
        _videoLoopButtonFocusNode.hasFocus ||
        _videoHdrButtonFocusNode.hasFocus ||
        _imageFitButtonFocusNode.hasFocus ||
        _wallpaperButtonFocusNode.hasFocus ||
        _closeButtonFocusNode.hasFocus) {
      _viewerFocusNode.requestFocus();
    }
    return null;
  }

  void _moveTo(int index) {
    final cubit = context.read<AssetViewerViewModel>();
    if (index < 0 || index >= cubit.state.assets.length) {
      return;
    }

    cubit.jumpTo(index);
    _scheduleWallpaperClock();
    _prefetchNearbyViewerImages(cubit.state.copyWith(currentIndex: index));
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
    );
  }

  void _prefetchNearbyViewerImages(AssetViewerState state) {
    final nearby = <List<String>>[];
    for (final offset in const [-2, -1, 1, 2, 3]) {
      final targetIndex = state.currentIndex + offset;
      if (targetIndex < 0 || targetIndex >= state.assets.length) {
        continue;
      }

      final asset = state.assets[targetIndex];
      if (asset.isVideo) {
        continue;
      }
      nearby.add(asset.thumbnailUrls);
    }

    if (nearby.isEmpty) {
      return;
    }

    context.read<AssetImageRepository>().prefetchImages(
      urls: nearby,
      accessToken: widget.accessToken,
      authMethod: widget.authMethod,
    );
  }

  bool get _hasAnyActionFocus =>
      _slideshowButtonFocusNode.hasFocus ||
      _videoPlayPauseButtonFocusNode.hasFocus ||
      _videoMuteButtonFocusNode.hasFocus ||
      _videoScrubberButtonFocusNode.hasFocus ||
      _videoResetButtonFocusNode.hasFocus ||
      _videoLoopButtonFocusNode.hasFocus ||
      _videoHdrButtonFocusNode.hasFocus ||
      _imageFitButtonFocusNode.hasFocus ||
      _wallpaperButtonFocusNode.hasFocus ||
      _closeButtonFocusNode.hasFocus;

  Future<void> _loadHdrPlaybackPreference() async {
    var enabled = false;
    try {
      enabled = await widget.hdrPlaybackPreference.load();
    } catch (error) {
      logger.warning('Could not load the HDR playback preference: $error');
    }

    if (!mounted) {
      return;
    }
    setState(() => _hdrPlaybackEnabled = enabled);
  }

  void _toggleHdrPlayback() {
    final currentValue = _hdrPlaybackEnabled;
    if (currentValue == null) {
      return;
    }

    final nextValue = !currentValue;
    setState(() => _hdrPlaybackEnabled = nextValue);
    _registerInteraction();
    unawaited(_saveHdrPlaybackPreference(nextValue));
  }

  Future<void> _saveHdrPlaybackPreference(bool enabled) async {
    try {
      await widget.hdrPlaybackPreference.save(enabled);
    } catch (error) {
      logger.warning('Could not save the HDR playback preference: $error');
    }
  }

  void _registerVideoScrubberHandle(_ViewerVideoScrubberHandle? handle) {
    if (!mounted) {
      return;
    }
    if (identical(_activeVideoScrubberHandle, handle)) {
      return;
    }
    setState(() {
      _activeVideoScrubberHandle = handle;
    });
  }

  void _handleVideoScrubberModeChanged(bool isActive) {
    if (!mounted || isActive) {
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !context.read<AssetViewerViewModel>().state.currentAsset.isVideo) {
        return;
      }
      _videoScrubberButtonFocusNode.requestFocus();
    });
  }

  void _handleFocusChange() {
    if (!mounted) {
      return;
    }

    if (_viewerFocusNode.hasFocus) {
      _registerInteraction();
      return;
    }

    if (_hasAnyActionFocus) {
      if (!_showChrome) {
        setState(() => _showChrome = true);
      }
    }
  }

  void _registerInteraction() {
    if (!mounted) {
      return;
    }

    if (_shouldIgnoreWallpaperExitForCurrentInteraction()) {
      return;
    }

    _hideWallpaperClock();
    if (!_showChrome) {
      setState(() => _showChrome = true);
    }

    _scheduleWallpaperClock();
  }

  Duration get _wallpaperClockDelay =>
      kDebugMode ? _wallpaperClockDebugDelay : _wallpaperClockReleaseDelay;

  bool get _currentAssetSupportsWallpaperClock =>
      !context.read<AssetViewerViewModel>().state.currentAsset.isVideo;

  void _hideWallpaperClock() {
    _wallpaperClockTimer?.cancel();
    _wallpaperClockTicker?.cancel();
    _wallpaperModeActive = false;
    _wallpaperModeActivatedAt = null;
    if (_showWallpaperClock) {
      setState(() => _showWallpaperClock = false);
    }
  }

  void _scheduleWallpaperClock() {
    _wallpaperClockTimer?.cancel();
    _wallpaperClockTicker?.cancel();
    if (!_currentAssetSupportsWallpaperClock) {
      if (_showWallpaperClock) {
        setState(() => _showWallpaperClock = false);
      }
      return;
    }

    _wallpaperClockTimer = Timer(_wallpaperClockDelay, () {
      if (!mounted ||
          !_currentAssetSupportsWallpaperClock ||
          _wallpaperModeActive) {
        return;
      }

      setState(() {
        _showWallpaperClock = true;
        _wallpaperClockNow = DateTime.now();
      });

      _wallpaperClockTicker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted ||
            !_showWallpaperClock ||
            !_currentAssetSupportsWallpaperClock) {
          return;
        }
        setState(() => _wallpaperClockNow = DateTime.now());
      });
    });
  }

  void _activateWallpaperMode() {
    if (!_currentAssetSupportsWallpaperClock) {
      return;
    }

    _wallpaperClockTimer?.cancel();
    _wallpaperClockTicker?.cancel();
    setState(() {
      _wallpaperModeActive = true;
      _wallpaperModeActivatedAt = DateTime.now();
      _showWallpaperClock = true;
      _showChrome = false;
      _wallpaperClockNow = DateTime.now();
    });
    _viewerFocusNode.requestFocus();
    _wallpaperClockTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted ||
          !_showWallpaperClock ||
          !_currentAssetSupportsWallpaperClock) {
        return;
      }
      setState(() => _wallpaperClockNow = DateTime.now());
    });
  }

  bool _shouldIgnoreWallpaperExitForCurrentInteraction() {
    if (!_wallpaperModeActive) {
      return false;
    }

    final activatedAt = _wallpaperModeActivatedAt;
    if (activatedAt == null) {
      return false;
    }

    return DateTime.now().difference(activatedAt) <
        const Duration(milliseconds: 250);
  }

  IconData _imageFitIcon(ViewerImageFitMode mode) {
    return switch (mode) {
      ViewerImageFitMode.contain => Icons.fit_screen_rounded,
      ViewerImageFitMode.fitWidth => Icons.width_full_rounded,
    };
  }
}
