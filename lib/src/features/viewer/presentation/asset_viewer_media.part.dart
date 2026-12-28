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
