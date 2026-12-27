part of 'asset_viewer_screen.dart';

class _ScrubberFocusMoveIntent extends Intent {
  const _ScrubberFocusMoveIntent(this.offset);

  final int offset;
}

class _ViewerPage extends StatelessWidget {
  const _ViewerPage({
    required this.asset,
    required this.accessToken,
    required this.authMethod,
    required this.fitMode,
    required this.hdrPlaybackEnabled,
    this.hlsSessionRepository,
    this.onRegisterVideoScrubberHandle,
    this.onVideoScrubberModeChanged,
  });

  final AssetSummary asset;
  final String accessToken;
  final ImmichAuthMethod authMethod;
  final ViewerImageFitMode fitMode;
  final bool? hdrPlaybackEnabled;
  final HlsSessionRepository? hlsSessionRepository;
  final ValueChanged<_ViewerVideoScrubberHandle?>?
  onRegisterVideoScrubberHandle;
  final ValueChanged<bool>? onVideoScrubberModeChanged;

  @override
  Widget build(BuildContext context) {
    if (asset.isVideo) {
      final hdrEnabled = hdrPlaybackEnabled;
      if (hdrEnabled == null) {
        return _ViewerVideoLoadingSurface(
          asset: asset,
          accessToken: accessToken,
          authMethod: authMethod,
        );
      }
      return _ViewerVideoPlayer(
        asset: asset,
        accessToken: accessToken,
        authMethod: authMethod,
        hdrPlaybackEnabled: hdrEnabled,
        hlsSessionRepository: hlsSessionRepository,
        onRegisterScrubberHandle: onRegisterVideoScrubberHandle,
        onScrubModeChanged: onVideoScrubberModeChanged,
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final fit = switch (fitMode) {
          ViewerImageFitMode.contain => BoxFit.contain,
          ViewerImageFitMode.fitWidth => BoxFit.fitWidth,
        };

        return InteractiveViewer(
          minScale: 1,
          maxScale: 4,
          child: SizedBox(
            width: constraints.maxWidth,
            height: constraints.maxHeight,
            child: AuthenticatedAssetImage(
              imageUrls: asset.displayUrls,
              placeholderImageUrls: asset.thumbnailUrls,
              placeholderBlurSigma: 16,
              accessToken: accessToken,
              authMethod: authMethod,
              requiresAuth: asset.requiresAuth,
              fit: fit,
              heroTag: 'asset-${asset.id}',
              placeholderIcon: Icons.photo_outlined,
              filterQuality: FilterQuality.low,
              loadingOverlay: const _ViewerMediaLoadingOverlay(),
              retainPreviousImageWhileLoading: true,
            ),
          ),
        );
      },
    );
  }
}

class _ViewerMediaLoadingOverlay extends StatelessWidget {
  const _ViewerMediaLoadingOverlay({this.progress});
  final double? progress;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SizedBox(
        width: 44,
        height: 44,
        child: CircularProgressIndicator(
          value: progress,
          strokeWidth: 3.5,
          backgroundColor: ZoraColors.text.withValues(alpha: 0.18),
          valueColor: const AlwaysStoppedAnimation<Color>(ZoraColors.text),
        ),
      ),
    );
  }
}

class _ViewerVideoPlayer extends StatefulWidget {
  const _ViewerVideoPlayer({
    required this.asset,
    required this.accessToken,
    required this.authMethod,
    required this.hdrPlaybackEnabled,
    this.hlsSessionRepository,
    this.onRegisterScrubberHandle,
    this.onScrubModeChanged,
  });

  final AssetSummary asset;
  final String accessToken;
  final ImmichAuthMethod authMethod;
  final bool hdrPlaybackEnabled;
  final HlsSessionRepository? hlsSessionRepository;
  final ValueChanged<_ViewerVideoScrubberHandle?>? onRegisterScrubberHandle;
  final ValueChanged<bool>? onScrubModeChanged;

  @override
  State<_ViewerVideoPlayer> createState() => _ViewerVideoPlayerState();
}

class _ViewerVideoPlayerState extends State<_ViewerVideoPlayer>
    implements RemotePlaybackTarget {
  static const _scrubDurations = <Duration>[
    Duration(seconds: 5),
    Duration(seconds: 10),
    Duration(seconds: 20),
  ];

  VideoPlayerController? _controller;
  Future<void>? _initializeFuture;
  double? _webLoadProgress;
  final FocusNode _focusNode = FocusNode(debugLabel: 'viewer-video-player');
  final List<FocusNode> _scrubFocusNodes = _scrubDurations
      .expand(
        (duration) => [
          FocusNode(debugLabel: 'viewer-video-back-${duration.inSeconds}'),
          FocusNode(debugLabel: 'viewer-video-forward-${duration.inSeconds}'),
        ],
      )
      .toList(growable: false);
  final FocusNode _closeScrubberFocusNode = FocusNode(
    debugLabel: 'viewer-video-close-scrubber',
  );
  bool _showChrome = true;
  bool _isScrubModeActive = false;
  bool _isLooping = true;
  final ValueNotifier<bool> mutedNotifier = ValueNotifier<bool>(false);
  bool? _wasPlaying;
  List<String> _nativePlayableUrls = const [];
  int _activeNativeUrlIndex = -1;
  bool _isInitializingNativeSource = false;
  bool _isSwitchingNativeSource = false;
  String? _hlsPlaylistUrl;
  String? _hlsSessionId;
  RemotePlaybackRegistry? _remotePlaybackRegistry;

  @override
  void initState() {
    super.initState();
    _remotePlaybackRegistry = maybeRemoteRepository<RemotePlaybackRegistry>(
      context,
    );
    _remotePlaybackRegistry?.register(this);
    _registerScrubberHandle();
    _initializePlayer();
  }

  @override
  bool get isRemotePlaybackAvailable =>
      _controller?.value.isInitialized ?? false;

  @override
  bool get supportsSeek => true;

  @override
  void togglePlayback() => unawaited(_togglePlayback());

  @override
  void seekBy(Duration delta) => unawaited(_seekRelative(delta));

  @override
  void didUpdateWidget(covariant _ViewerVideoPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.onRegisterScrubberHandle != widget.onRegisterScrubberHandle) {
      _registerScrubberHandle();
    }
    if (oldWidget.onScrubModeChanged != widget.onScrubModeChanged) {
      widget.onScrubModeChanged?.call(_isScrubModeActive);
    }
    if (oldWidget.asset.id != widget.asset.id ||
        oldWidget.accessToken != widget.accessToken ||
        oldWidget.hdrPlaybackEnabled != widget.hdrPlaybackEnabled) {
      _isScrubModeActive = false;
      mutedNotifier.value = false;
      unawaited(_restartPlayer());
    }
  }

  @override
  void dispose() {
    _remotePlaybackRegistry?.unregister(this);
    widget.onRegisterScrubberHandle?.call(null);
    widget.onScrubModeChanged?.call(false);
    _focusNode.dispose();
    for (final focusNode in _scrubFocusNodes) {
      focusNode.dispose();
    }
    _closeScrubberFocusNode.dispose();
    _endHlsSession();
    _disposeController();
    mutedNotifier.dispose();
    super.dispose();
  }

  Future<void> _beginHlsSession(String playlistUrl) async {
    final repository = widget.hlsSessionRepository;
    if (repository == null) {
      return;
    }
    final sessionId = await repository.resolveSessionId(
      playlistUrl,
      headers: ImmichHeaders.mediaHeaders(
        token: widget.accessToken,
        authMethod: widget.authMethod,
      ),
    );
    if (!mounted || sessionId == null) {
      return;
    }
    _hlsPlaylistUrl = playlistUrl;
    _hlsSessionId = sessionId;
  }

  void _endHlsSession() {
    final repository = widget.hlsSessionRepository;
    final playlistUrl = _hlsPlaylistUrl;
    final sessionId = _hlsSessionId;
    if (repository == null || playlistUrl == null || sessionId == null) {
      return;
    }
    _hlsPlaylistUrl = null;
    _hlsSessionId = null;
    unawaited(
      repository.endSession(
        mainPlaylistUrl: playlistUrl,
        sessionId: sessionId,
        headers: ImmichHeaders.mediaHeaders(
          token: widget.accessToken,
          authMethod: widget.authMethod,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return RebuildTracker(surface: 'viewer.video', child: _buildVideoSurface());
  }

  Widget _buildVideoSurface() {
    final controller = _controller;
    if (controller == null || _initializeFuture == null) {
      return _ViewerVideoLoadingSurface(
        asset: widget.asset,
        accessToken: widget.accessToken,
        authMethod: widget.authMethod,
        progress: _webLoadProgress,
      );
    }

    return FutureBuilder<void>(
      future: _initializeFuture,
      builder: (context, snapshot) {
        final Widget child;
        if (snapshot.connectionState != ConnectionState.done) {
          child = _ViewerVideoLoadingSurface(
            key: ValueKey<String>('video-loading-${widget.asset.id}'),
            asset: widget.asset,
            accessToken: widget.accessToken,
            authMethod: widget.authMethod,
            progress: _webLoadProgress,
          );
        } else if (snapshot.hasError || !controller.value.isInitialized) {
          child = const _VideoPlayerError(key: ValueKey<String>('video-error'));
        } else {
          child = _ViewerVideoContent(
            key: ValueKey<String>('video-ready-${widget.asset.id}'),
            controller: controller,
            focusNode: _focusNode,
            scrubFocusNodes: _scrubFocusNodes,
            closeScrubberFocusNode: _closeScrubberFocusNode,
            showChrome: _showChrome,
            isScrubModeActive: _isScrubModeActive,
            onSurfaceTap: _handleSurfaceTap,
            onTogglePlayback: _togglePlayback,
            onSeekRelative: _seekRelative,
            onExitScrubMode: _exitScrubMode,
          );
        }

        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, animation) {
            return FadeTransition(opacity: animation, child: child);
          },
          child: child,
        );
      },
    );
  }

  Future<void> _initializePlayer() async {
    final playableUrls = _resolvePlayableVideoUrls();
    if (playableUrls.isEmpty) {
      return;
    }

    setState(() {
      _webLoadProgress = null;
    });

    if (kIsWeb && widget.asset.requiresAuth) {
      setState(() {
        _initializeFuture = _initializeAuthenticatedWebPlayer(
          playableUrls.first,
        );
      });
      return;
    }

    _nativePlayableUrls = playableUrls;
    _activeNativeUrlIndex = -1;
    setState(() {
      _initializeFuture = _initializeNativePlayer(playableUrls);
    });
  }

  Future<void> _initializeNativePlayer(
    List<String> playableUrls, {
    int startIndex = 0,
  }) async {
    Object? lastError;

    for (var index = startIndex; index < playableUrls.length; index += 1) {
      final playableUrl = playableUrls[index];
      final controller = VideoPlayerController.networkUrl(
        Uri.parse(playableUrl),
        httpHeaders: widget.asset.requiresAuth
            ? ImmichHeaders.mediaHeaders(
                token: widget.accessToken,
                authMethod: widget.authMethod,
              )
            : const <String, String>{},
        videoPlayerOptions: VideoPlayerOptions(
          mixWithOthers: false,
          allowBackgroundPlayback: false,
        ),
        viewType: nativeVideoViewType(
          defaultTargetPlatform,
          hdrEnabled: widget.hdrPlaybackEnabled,
        ),
      );
      controller.addListener(_handleControllerUpdate);

      try {
        _isInitializingNativeSource = true;
        _activeNativeUrlIndex = index;
        _controller = controller;
        await controller.initialize();
        _isLooping = true;
        await controller.setLooping(_isLooping);
        await controller.setVolume(mutedNotifier.value ? 0 : 1);
        await controller.play();
        _isInitializingNativeSource = false;
        _registerScrubberHandle();
        if (playableUrl.endsWith('.m3u8')) {
          unawaited(_beginHlsSession(playableUrl));
        }
        return;
      } catch (error) {
        _isInitializingNativeSource = false;
        lastError = error;
        controller.removeListener(_handleControllerUpdate);
        await controller.dispose();
        if (identical(_controller, controller)) {
          _controller = null;
        }
      }
    }

    if (lastError != null) {
      throw lastError;
    }
  }

  Future<void> _fallbackFromNativePlaybackError(
    VideoPlayerController failedController,
  ) async {
    if (_isSwitchingNativeSource ||
        _isInitializingNativeSource ||
        !identical(_controller, failedController)) {
      return;
    }

    final nextIndex = _activeNativeUrlIndex + 1;
    if (nextIndex < 0 || nextIndex >= _nativePlayableUrls.length) {
      return;
    }

    _endHlsSession();
    _isSwitchingNativeSource = true;
    logger.warning(
      'Native video source ${_activeNativeUrlIndex + 1} failed during playback; trying compatibility source ${nextIndex + 1}. '
      '${failedController.value.errorDescription ?? ''}',
    );
    failedController.removeListener(_handleControllerUpdate);
    if (identical(_controller, failedController)) {
      _controller = null;
    }
    await failedController.dispose();

    if (!mounted) {
      _isSwitchingNativeSource = false;
      return;
    }

    _wasPlaying = null;
    final initializeFuture = _initializeNativePlayer(
      _nativePlayableUrls,
      startIndex: nextIndex,
    );
    setState(() {
      _initializeFuture = initializeFuture;
      _showChrome = true;
    });

    try {
      await initializeFuture;
    } catch (_) {
      // FutureBuilder renders the terminal error when no source can play.
    } finally {
      _isSwitchingNativeSource = false;
    }
  }

  Future<void> _initializeAuthenticatedWebPlayer(String playableUrl) async {
    final playableUri = Uri.parse(playableUrl);
    if (canUseDirectBrowserMediaPlayback(playableUri)) {
      try {
        await _initializeDirectWebPlayer(playableUri);
        return;
      } catch (_) {
        markDirectBrowserMediaPlaybackFailure(playableUri);
        final failedController = _controller;
        _controller = null;
        if (failedController != null) {
          await failedController.dispose();
        }
      }
    }

    await _initializeBlobBackedWebPlayer(playableUrl);
  }

  Future<void> _initializeDirectWebPlayer(Uri playableUri) async {
    final controller = VideoPlayerController.networkUrl(
      playableUri,
      videoPlayerOptions: VideoPlayerOptions(
        mixWithOthers: false,
        allowBackgroundPlayback: false,
      ),
    );
    controller.addListener(_handleControllerUpdate);

    _controller = controller;
    await controller.initialize();
    _isLooping = true;
    await controller.setLooping(_isLooping);
    await controller.setVolume(mutedNotifier.value ? 0 : 1);
    _registerScrubberHandle();
  }

  Future<void> _initializeBlobBackedWebPlayer(String playableUrl) async {
    final objectUrl = await WebAuthenticatedVideoCache.instance.getObjectUrl(
      sourceUrl: playableUrl,
      accessToken: widget.accessToken,
      authMethod: widget.authMethod,
      onReceiveProgress: (received, total) {
        if (!mounted) {
          return;
        }

        final progress = total > 0 ? (received / total).clamp(0, 1) : null;
        setState(() {
          _webLoadProgress = progress?.toDouble();
        });
      },
    );
    await _initializeDirectWebPlayer(Uri.parse(objectUrl));
    if (mounted) {
      setState(() {
        _webLoadProgress = 1;
      });
    }
  }

  List<String> _resolvePlayableVideoUrls() {
    final hlsUrl = widget.asset.hlsUrl;
    final preferHls = !kIsWeb && hlsUrl != null;
    final candidates = <String>[
      if (preferHls) hlsUrl,
      ...widget.asset.displayUrls,
    ];
    return resolvePlayableVideoUrls(
      candidates,
      hdrEnabled: widget.hdrPlaybackEnabled,
      preferHls: preferHls,
    );
  }

  Future<void> _restartPlayer() async {
    _endHlsSession();
    await _disposeController();
    if (!mounted) {
      return;
    }
    _registerScrubberHandle();
    await _initializePlayer();
  }

  Future<void> _toggleMute() async {
    mutedNotifier.value = !mutedNotifier.value;
    final controller = _controller;
    if (controller != null && controller.value.isInitialized) {
      await controller.setVolume(mutedNotifier.value ? 0 : 1);
    }
    if (mounted) {
      setState(() => _showChrome = true);
    }
    _registerScrubberHandle();
  }

  Future<void> _togglePlayback() async {
    final controller = _controller;
    if (controller == null) {
      return;
    }

    if (controller.value.isPlaying) {
      await controller.pause();
    } else {
      await controller.play();
    }

    if (mounted) {
      setState(() {
        _showChrome = true;
      });
    }
  }

  Future<void> _disposeController() async {
    final controller = _controller;
    _controller = null;
    _initializeFuture = null;
    _webLoadProgress = null;
    _wasPlaying = null;
    _nativePlayableUrls = const [];
    _activeNativeUrlIndex = -1;
    _isInitializingNativeSource = false;
    _isSwitchingNativeSource = false;
    if (controller != null) {
      controller.removeListener(_handleControllerUpdate);
      await controller.dispose();
    }
  }

  void _handleSurfaceTap() {
    final controller = _controller;
    if (controller == null) {
      return;
    }

    if (_isScrubModeActive) {
      _exitScrubMode();
      return;
    }

    setState(() {
      _showChrome = !_showChrome;
    });

    if (_showChrome) {
      return;
    }
  }

  void _handleControllerUpdate() {
    final controller = _controller;
    if (controller == null || !mounted) {
      return;
    }

    if (controller.value.hasError && !kIsWeb) {
      unawaited(_fallbackFromNativePlaybackError(controller));
      return;
    }

    if (!controller.value.isInitialized) {
      return;
    }

    final isPlaying = controller.value.isPlaying;
    if (_wasPlaying == isPlaying) {
      return;
    }
    _wasPlaying = isPlaying;
    _registerScrubberHandle();

    if (!isPlaying) {
      if (!_showChrome) {
        setState(() {
          _showChrome = true;
        });
      }
      return;
    }
  }

  void _registerScrubberHandle() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      widget.onRegisterScrubberHandle?.call(
        _ViewerVideoScrubberHandle(
          togglePlayback: _togglePlayback,
          activate: _activateScrubMode,
          reset: _resetPlayback,
          toggleLooping: _toggleLooping,
          toggleMute: _toggleMute,
          isAvailable: () => _controller?.value.isInitialized ?? false,
          isPlaying: () => _controller?.value.isPlaying ?? false,
          isScrubModeActive: () => _isScrubModeActive,
          isLooping: () => _isLooping,
          muted: mutedNotifier,
        ),
      );
    });
  }

  void _activateScrubMode() {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return;
    }

    if (mounted) {
      setState(() {
        _showChrome = true;
        _isScrubModeActive = true;
      });
    }
    widget.onScrubModeChanged?.call(true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _scrubFocusNodes.first.requestFocus();
    });
  }

  void _exitScrubMode() {
    if (!_isScrubModeActive || !mounted) {
      return;
    }
    setState(() {
      _isScrubModeActive = false;
      _showChrome = true;
    });
    widget.onScrubModeChanged?.call(false);
  }

  Future<void> _seekRelative(Duration delta) async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return;
    }

    final duration = controller.value.duration;
    final position = controller.value.position;
    var nextPosition = position + delta;
    if (nextPosition < Duration.zero) {
      nextPosition = Duration.zero;
    }
    if (nextPosition > duration) {
      nextPosition = duration;
    }
    await controller.seekTo(nextPosition);
    if (mounted) {
      setState(() {
        _showChrome = true;
      });
    }
  }

  Future<void> _resetPlayback() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return;
    }

    await controller.seekTo(Duration.zero);
    if (mounted) {
      setState(() {
        _showChrome = true;
      });
    }
  }

  Future<void> _toggleLooping() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return;
    }

    final nextLooping = !_isLooping;
    await controller.setLooping(nextLooping);
    if (!mounted) {
      return;
    }
    setState(() {
      _isLooping = nextLooping;
      _showChrome = true;
    });
    _registerScrubberHandle();
  }
}

class _ViewerVideoLoadingSurface extends StatelessWidget {
  const _ViewerVideoLoadingSurface({
    super.key,
    required this.asset,
    required this.accessToken,
    required this.authMethod,
    this.progress,
  });

  final AssetSummary asset;
  final String accessToken;
  final ImmichAuthMethod authMethod;
  final double? progress;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        AuthenticatedAssetImage(
          imageUrls: asset.thumbnailUrls,
          accessToken: accessToken,
          authMethod: authMethod,
          requiresAuth: asset.requiresAuth,
          fit: BoxFit.contain,
          heroTag: 'asset-${asset.id}',
          filterQuality: FilterQuality.medium,
          placeholderIcon: Icons.videocam_outlined,
          placeholderBlurSigma: 16,
          loadingOverlay: const SizedBox.shrink(),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: ZoraColors.media.withValues(alpha: 0.24),
          ),
          child: _ViewerMediaLoadingOverlay(progress: progress),
        ),
      ],
    );
  }
}

class _ViewerVideoContent extends StatelessWidget {
  const _ViewerVideoContent({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.scrubFocusNodes,
    required this.closeScrubberFocusNode,
    required this.showChrome,
    required this.isScrubModeActive,
    required this.onSurfaceTap,
    required this.onTogglePlayback,
    required this.onSeekRelative,
    required this.onExitScrubMode,
  });

  final VideoPlayerController controller;
  final FocusNode focusNode;
  final List<FocusNode> scrubFocusNodes;
  final FocusNode closeScrubberFocusNode;
  final bool showChrome;
  final bool isScrubModeActive;
  final VoidCallback onSurfaceTap;
  final VoidCallback onTogglePlayback;
  final ValueChanged<Duration> onSeekRelative;
  final VoidCallback onExitScrubMode;

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: focusNode,
      autofocus: true,
      onKeyEvent: (_, event) {
        if (event is! KeyDownEvent) {
          return KeyEventResult.ignored;
        }

        final key = event.logicalKey;
        if (key == LogicalKeyboardKey.mediaPlayPause ||
            key == LogicalKeyboardKey.mediaPlay ||
            key == LogicalKeyboardKey.mediaPause ||
            key == LogicalKeyboardKey.select ||
            key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.space) {
          onTogglePlayback();
          return KeyEventResult.handled;
        }

        return KeyEventResult.ignored;
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          Center(
            child: AspectRatio(
              aspectRatio: controller.value.aspectRatio == 0
                  ? 16 / 9
                  : controller.value.aspectRatio,
              child: VideoPlayer(controller),
            ),
          ),
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onSurfaceTap,
              child: const SizedBox.expand(),
            ),
          ),
          Positioned(
            left: Space.s32,
            right: Space.s32,
            top: 0,
            bottom: 0,
            child: AnimatedOpacity(
              opacity: isScrubModeActive ? 1 : 0,
              duration: const Duration(milliseconds: 180),
              child: IgnorePointer(
                ignoring: !isScrubModeActive,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(color: ZoraColors.media.withValues(alpha: 0.58)),
                    _ViewerVideoScrubberPanel(
                      controller: controller,
                      scrubFocusNodes: scrubFocusNodes,
                      closeFocusNode: closeScrubberFocusNode,
                      onSeekRelative: onSeekRelative,
                      onClose: onExitScrubMode,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ViewerVideoScrubberPanel extends StatelessWidget {
  const _ViewerVideoScrubberPanel({
    required this.controller,
    required this.scrubFocusNodes,
    required this.closeFocusNode,
    required this.onSeekRelative,
    required this.onClose,
  });

  final VideoPlayerController controller;
  final List<FocusNode> scrubFocusNodes;
  final FocusNode closeFocusNode;
  final ValueChanged<Duration> onSeekRelative;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final orderedFocusNodes = <FocusNode>[
      scrubFocusNodes[4],
      scrubFocusNodes[2],
      scrubFocusNodes[0],
      closeFocusNode,
      scrubFocusNodes[1],
      scrubFocusNodes[3],
      scrubFocusNodes[5],
    ];

    return Center(
      child: ValueListenableBuilder<VideoPlayerValue>(
        valueListenable: controller,
        builder: (context, value, _) {
          final theme = Theme.of(context);
          final duration = value.duration;
          final position = value.position;
          final clampedPosition = position > duration ? duration : position;

          return Shortcuts(
            shortcuts: const <ShortcutActivator, Intent>{
              SingleActivator(LogicalKeyboardKey.arrowLeft):
                  _ScrubberFocusMoveIntent(-1),
              SingleActivator(LogicalKeyboardKey.arrowRight):
                  _ScrubberFocusMoveIntent(1),
              SingleActivator(LogicalKeyboardKey.arrowUp): DoNothingIntent(),
              SingleActivator(LogicalKeyboardKey.arrowDown): DoNothingIntent(),
            },
            child: Actions(
              actions: <Type, Action<Intent>>{
                _ScrubberFocusMoveIntent:
                    CallbackAction<_ScrubberFocusMoveIntent>(
                      onInvoke: (intent) {
                        final currentIndex = orderedFocusNodes.indexWhere(
                          (node) => node.hasFocus,
                        );
                        final safeIndex = currentIndex < 0 ? 0 : currentIndex;
                        final nextIndex = (safeIndex + intent.offset).clamp(
                          0,
                          orderedFocusNodes.length - 1,
                        );
                        orderedFocusNodes[nextIndex].requestFocus();
                        return null;
                      },
                    ),
              },
              child: FocusTraversalGroup(
                policy: OrderedTraversalPolicy(),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: ZoraColors.media.withValues(alpha: 0.82),
                    borderRadius: BorderRadius.circular(Radii.card),
                    border: Border.all(
                      color: ZoraColors.text.withValues(alpha: 0.12),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: Space.s32,
                      vertical: Space.s24,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.video_settings_rounded,
                              color: ZoraColors.text,
                              size: 18,
                            ),
                            const SizedBox(width: Space.s12),
                            Text(
                              'Video scrubber',
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: ZoraColors.text,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: Space.s12),
                        Text(
                          '${_formatVideoPosition(clampedPosition)} / ${_formatVideoPosition(duration)}',
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: ZoraColors.text,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: Space.s8),
                        Text(
                          'Choose a jump size and press OK.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: ZoraColors.text.withValues(alpha: 0.72),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: Space.s24),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: Space.s12,
                          runSpacing: Space.s12,
                          children: [
                            _ViewerVideoScrubActionButton(
                              focusNode: scrubFocusNodes[4],
                              label: '-20s',
                              onPressed: () => onSeekRelative(
                                -_ViewerVideoPlayerState._scrubDurations[2],
                              ),
                            ),
                            _ViewerVideoScrubActionButton(
                              focusNode: scrubFocusNodes[2],
                              label: '-10s',
                              onPressed: () => onSeekRelative(
                                -_ViewerVideoPlayerState._scrubDurations[1],
                              ),
                            ),
                            _ViewerVideoScrubActionButton(
                              focusNode: scrubFocusNodes[0],
                              label: '-5s',
                              onPressed: () => onSeekRelative(
                                -_ViewerVideoPlayerState._scrubDurations[0],
                              ),
                            ),
                            _ViewerVideoScrubActionButton(
                              focusNode: closeFocusNode,
                              icon: Icons.close_rounded,
                              semanticsLabel: 'Close',
                              onPressed: onClose,
                            ),
                            _ViewerVideoScrubActionButton(
                              focusNode: scrubFocusNodes[1],
                              label: '+5s',
                              onPressed: () => onSeekRelative(
                                _ViewerVideoPlayerState._scrubDurations[0],
                              ),
                            ),
                            _ViewerVideoScrubActionButton(
                              focusNode: scrubFocusNodes[3],
                              label: '+10s',
                              onPressed: () => onSeekRelative(
                                _ViewerVideoPlayerState._scrubDurations[1],
                              ),
                            ),
                            _ViewerVideoScrubActionButton(
                              focusNode: scrubFocusNodes[5],
                              label: '+20s',
                              onPressed: () => onSeekRelative(
                                _ViewerVideoPlayerState._scrubDurations[2],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ViewerVideoScrubActionButton extends StatefulWidget {
  const _ViewerVideoScrubActionButton({
    required this.focusNode,
    required this.onPressed,
    this.label,
    this.icon,
    this.semanticsLabel,
  });

  final FocusNode focusNode;
  final String? label;
  final VoidCallback onPressed;
  final IconData? icon;
  final String? semanticsLabel;

  @override
  State<_ViewerVideoScrubActionButton> createState() =>
      _ViewerVideoScrubActionButtonState();
}

class _ViewerVideoScrubActionButtonState
    extends State<_ViewerVideoScrubActionButton> {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return TvFocusable(
      focusNode: widget.focusNode,
      onPressed: widget.onPressed,
      builder: (context, focusState) {
        final isFocused = focusState.isFocused;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(
            horizontal: Space.s16,
            vertical: Space.s16,
          ),
          decoration: BoxDecoration(
            color: isFocused
                ? ZoraColors.focus.withValues(alpha: 0.24)
                : ZoraColors.text.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(Radii.card),
            border: Border.all(
              color: isFocused
                  ? ZoraColors.focus
                  : ZoraColors.text.withValues(alpha: 0.12),
              width: isFocused ? 2.4 : 1.2,
            ),
            boxShadow: isFocused
                ? [
                    BoxShadow(
                      color: ZoraColors.focusHalo,
                      blurRadius: 22,
                      spreadRadius: 2,
                    ),
                  ]
                : const [],
          ),
          child: Semantics(
            button: true,
            label: widget.semanticsLabel ?? widget.label,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.icon != null) ...[
                  Icon(widget.icon, color: ZoraColors.text, size: 18),
                  if (widget.label != null) const SizedBox(width: Space.s8),
                ],
                if (widget.label != null)
                  Text(
                    widget.label!,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: ZoraColors.text,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

String _formatVideoPosition(Duration duration) {
  final totalSeconds = duration.inSeconds;
  final hours = totalSeconds ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  final seconds = totalSeconds % 60;
  if (hours > 0) {
    return '$hours:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }
  return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
}

class _VideoPlayerError extends StatelessWidget {
  const _VideoPlayerError({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(Space.s32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.smart_display_outlined,
              size: 40,
              color: ZoraColors.text,
            ),
            SizedBox(height: Space.s16),
            Text(
              'This video could not be played',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: ZoraColors.text,
              ),
            ),
            SizedBox(height: Space.s12),
            Text(
              'Try another asset or reconnect to the server and try again.',
              textAlign: TextAlign.center,
              style: TextStyle(color: ZoraColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
