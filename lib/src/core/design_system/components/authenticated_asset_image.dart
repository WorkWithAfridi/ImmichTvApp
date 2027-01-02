import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'dart:ui' as ui;

import '../../domain/entities/immich_auth_method.dart';
import '../../network/immich_dio_factory.dart';
import '../../network/immich_headers.dart';
import '../../network/image_retry_policy.dart';
import 'loading_skeleton.dart';
import '../foundations/zora_colors.dart';
import '../foundations/zora_layout.dart';

class AuthenticatedAssetImage extends StatefulWidget {
  const AuthenticatedAssetImage({
    super.key,
    required this.imageUrls,
    required this.accessToken,
    this.authMethod = ImmichAuthMethod.password,
    this.requiresAuth = true,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.heroTag,
    this.borderRadius,
    this.placeholderIcon = Icons.image_outlined,
    this.filterQuality = FilterQuality.low,
    this.loadingPlaceholder,
    this.placeholderImageUrls,
    this.placeholderBlurSigma,
    this.loadingOverlay,
    this.fadeInDuration = const Duration(milliseconds: 320),
    this.retainPreviousImageWhileLoading = false,
    this.retryPolicy = const ImageRetryPolicy(),
  });

  final List<String> imageUrls;
  final String accessToken;
  final ImmichAuthMethod authMethod;
  final bool requiresAuth;
  final BoxFit fit;
  final Alignment alignment;
  final String? heroTag;
  final double? borderRadius;
  final IconData placeholderIcon;
  final FilterQuality filterQuality;
  final Widget? loadingPlaceholder;
  final List<String>? placeholderImageUrls;
  final double? placeholderBlurSigma;
  final Widget? loadingOverlay;
  final Duration fadeInDuration;
  final bool retainPreviousImageWhileLoading;
  final ImageRetryPolicy retryPolicy;

  @override
  State<AuthenticatedAssetImage> createState() =>
      _AuthenticatedAssetImageState();
}

class _AuthenticatedAssetImageState extends State<AuthenticatedAssetImage> {
  static final Dio _webImageDio = ImmichDioFactory.create();

  int _urlIndex = 0;
  int _retryCount = 0;
  bool _isAdvancingUrl = false;
  String? _webImageUrl;
  Future<Uint8List>? _webImageFuture;
  bool _hasLoadedFrame = false;
  bool _isTransitionLoading = false;
  Uint8List? _lastCompletedWebImageBytes;

  @override
  void initState() {
    super.initState();
  }

  @override
  void didUpdateWidget(covariant AuthenticatedAssetImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.accessToken != widget.accessToken ||
        oldWidget.authMethod != widget.authMethod ||
        oldWidget.requiresAuth != widget.requiresAuth ||
        oldWidget.imageUrls.join('|') != widget.imageUrls.join('|')) {
      _resetImageState(
        preserveVisibleFrame:
            widget.retainPreviousImageWhileLoading && _hasLoadedFrame,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final primaryUrl = widget.imageUrls.isNotEmpty
        ? widget.imageUrls.first
        : null;
    if (primaryUrl != null && primaryUrl.startsWith('mock://')) {
      Widget child = _MockAssetArt(imageUrl: primaryUrl, fit: widget.fit);
      if (widget.borderRadius != null) {
        child = ClipRRect(
          borderRadius: BorderRadius.circular(widget.borderRadius!),
          child: child,
        );
      }

      if (widget.heroTag != null) {
        child = Hero(tag: widget.heroTag!, child: child);
      }

      return child;
    }

    if (widget.imageUrls.isEmpty) {
      return _wrapImage(
        _ImagePlaceholder(
          child: Icon(
            widget.placeholderIcon,
            color: ZoraColors.textMuted,
            size: 30,
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final currentUrl = widget.imageUrls[_urlIndex];
        final targetSize = _resolveDecodeSize(context, constraints);

        if (kIsWeb && widget.requiresAuth) {
          return _buildWebAuthenticatedImage(
            currentUrl: currentUrl,
            targetSize: targetSize,
          );
        }

        return _wrapImage(
          _buildAnimatedImageStack(
            image: Image.network(
              currentUrl,
              key: ValueKey<String>('image-$currentUrl-r$_retryCount'),
              headers: widget.requiresAuth
                  ? ImmichHeaders.mediaHeaders(
                      token: widget.accessToken,
                      authMethod: widget.authMethod,
                    )
                  : null,
              fit: widget.fit,
              alignment: widget.alignment,
              gaplessPlayback: true,
              filterQuality: widget.filterQuality,
              cacheWidth: targetSize.cacheWidth,
              cacheHeight: targetSize.cacheHeight,
              frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
                final hasFrame = wasSynchronouslyLoaded || frame != null;
                _updateLoadedFrame(hasFrame);
                return child;
              },
              errorBuilder: (context, error, stackTrace) {
                _handleImageError(error);
                return _ImagePlaceholder(
                  child: Icon(
                    widget.placeholderIcon,
                    color: ZoraColors.textMuted,
                    size: 30,
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _buildWebAuthenticatedImage({
    required String currentUrl,
    required _DecodeTargetSize targetSize,
  }) {
    final future = _resolveWebImageFuture(currentUrl);

    return FutureBuilder<Uint8List>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          if (_canRetainCurrentFrame && _lastCompletedWebImageBytes != null) {
            return _wrapImage(
              _buildRetainedLoadingOverlayStack(
                image: Image.memory(
                  _lastCompletedWebImageBytes!,
                  fit: widget.fit,
                  alignment: widget.alignment,
                  gaplessPlayback: true,
                  filterQuality: widget.filterQuality,
                  cacheWidth: targetSize.cacheWidth,
                  cacheHeight: targetSize.cacheHeight,
                ),
              ),
            );
          }
          return _wrapImage(_buildLoadingPlaceholderStack());
        }

        if (snapshot.hasError || !snapshot.hasData) {
          _advanceToNextUrl();
          return _wrapImage(
            _ImagePlaceholder(
              child: Icon(
                widget.placeholderIcon,
                color: ZoraColors.textMuted,
                size: 30,
              ),
            ),
          );
        }

        return _wrapImage(
          _buildAnimatedImageStack(
            image: Image.memory(
              snapshot.data!,
              fit: widget.fit,
              alignment: widget.alignment,
              gaplessPlayback: true,
              filterQuality: widget.filterQuality,
              cacheWidth: targetSize.cacheWidth,
              cacheHeight: targetSize.cacheHeight,
              frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
                final hasFrame = wasSynchronouslyLoaded || frame != null;
                _updateLoadedFrame(
                  hasFrame,
                  loadedWebImageBytes: snapshot.data,
                );
                return child;
              },
              errorBuilder: (context, error, stackTrace) {
                _handleImageError(error);
                return _ImagePlaceholder(
                  child: Icon(
                    widget.placeholderIcon,
                    color: ZoraColors.textMuted,
                    size: 30,
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  bool get _canRetainCurrentFrame =>
      widget.retainPreviousImageWhileLoading &&
      _hasLoadedFrame &&
      _isTransitionLoading;

  void _resetImageState({bool preserveVisibleFrame = false}) {
    _urlIndex = 0;
    _retryCount = 0;
    _isAdvancingUrl = false;
    _webImageUrl = null;
    _webImageFuture = null;
    _hasLoadedFrame = preserveVisibleFrame;
    _isTransitionLoading = preserveVisibleFrame;
    if (!preserveVisibleFrame) {
      _lastCompletedWebImageBytes = null;
    }
  }

  void _advanceToNextUrl() {
    if (_isAdvancingUrl || _urlIndex >= widget.imageUrls.length - 1) {
      return;
    }

    _retryCount = 0;

    _isAdvancingUrl = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }

      setState(() {
        _urlIndex += 1;
        _isAdvancingUrl = false;
        _webImageUrl = null;
        _webImageFuture = null;
        final preserveVisibleFrame =
            widget.retainPreviousImageWhileLoading &&
            (_hasLoadedFrame || _isTransitionLoading);
        _hasLoadedFrame = preserveVisibleFrame;
        _isTransitionLoading = preserveVisibleFrame;
        if (!preserveVisibleFrame) {
          _lastCompletedWebImageBytes = null;
        }
      });
    });
  }

  void _handleImageError(Object error) {
    if (widget.retryPolicy.shouldRetry(_retryCount, error)) {
      final attempt = _retryCount;
      _retryCount += 1;
      Future<void>.delayed(widget.retryPolicy.delayFor(attempt)).then((_) {
        if (!mounted) {
          return;
        }
        setState(() {});
      });
      return;
    }

    _retryCount = 0;
    if (_urlIndex >= widget.imageUrls.length - 1) {
      if (!mounted) {
        return;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }
        setState(() {
          _hasLoadedFrame = false;
          _isTransitionLoading = false;
          _lastCompletedWebImageBytes = null;
        });
      });
      return;
    }
    _advanceToNextUrl();
  }

  Widget _buildAnimatedImageStack({required Widget image}) {
    if (_canRetainCurrentFrame) {
      return _buildRetainedLoadingOverlayStack(image: image);
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        AnimatedOpacity(
          opacity: _hasLoadedFrame ? 0 : 1,
          duration: widget.fadeInDuration,
          curve: Curves.easeOutCubic,
          child: _buildLoadingPlaceholderStack(),
        ),
        TweenAnimationBuilder<double>(
          tween: Tween<double>(
            begin: _hasLoadedFrame ? 1 : 0,
            end: _hasLoadedFrame ? 1 : 0,
          ),
          duration: widget.fadeInDuration,
          curve: Curves.easeOutCubic,
          builder: (context, value, child) {
            final scale = 0.985 + (0.015 * value);
            return Opacity(
              opacity: value,
              child: Transform.scale(scale: scale, child: child),
            );
          },
          child: image,
        ),
      ],
    );
  }

  Widget _buildRetainedLoadingOverlayStack({required Widget image}) {
    return Stack(
      fit: StackFit.expand,
      children: [
        image,
        if (widget.loadingOverlay != null)
          Center(child: IgnorePointer(child: widget.loadingOverlay!)),
      ],
    );
  }

  Widget _buildLoadingPlaceholderStack() {
    final placeholderLayer = _buildPlaceholderImageLayer();
    final loadingLayer =
        widget.loadingOverlay ??
        widget.loadingPlaceholder ??
        const LoadingSkeleton(showBorder: true);

    return Stack(
      fit: StackFit.expand,
      children: [
        placeholderLayer ??
            _ImagePlaceholder(child: Center(child: loadingLayer)),
        if (placeholderLayer != null)
          Center(child: IgnorePointer(child: loadingLayer)),
      ],
    );
  }

  Widget? _buildPlaceholderImageLayer() {
    final placeholderImageUrls = widget.placeholderImageUrls;
    if (placeholderImageUrls == null || placeholderImageUrls.isEmpty) {
      return null;
    }

    Widget placeholder = AuthenticatedAssetImage(
      imageUrls: placeholderImageUrls,
      accessToken: widget.accessToken,
      authMethod: widget.authMethod,
      requiresAuth: widget.requiresAuth,
      fit: widget.fit,
      alignment: widget.alignment,
      borderRadius: widget.borderRadius,
      placeholderIcon: widget.placeholderIcon,
      filterQuality: FilterQuality.low,
      fadeInDuration: Duration.zero,
      loadingPlaceholder: const SizedBox.shrink(),
    );

    final blurSigma = widget.placeholderBlurSigma;
    if (blurSigma != null && blurSigma > 0) {
      placeholder = ImageFiltered(
        imageFilter: ui.ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: placeholder,
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        placeholder,
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0x33000000), Color(0x55000000)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
        ),
      ],
    );
  }

  void _updateLoadedFrame(bool hasFrame, {Uint8List? loadedWebImageBytes}) {
    if (!hasFrame || !mounted || (_hasLoadedFrame && !_isTransitionLoading)) {
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _hasLoadedFrame = true;
        _isTransitionLoading = false;
        if (loadedWebImageBytes != null) {
          _lastCompletedWebImageBytes = loadedWebImageBytes;
        }
      });
    });
  }

  Future<Uint8List> _resolveWebImageFuture(String currentUrl) {
    if (_webImageUrl == currentUrl && _webImageFuture != null) {
      return _webImageFuture!;
    }

    _webImageUrl = currentUrl;
    _webImageFuture = _fetchWebImageBytes(currentUrl);
    return _webImageFuture!;
  }

  Future<Uint8List> _fetchWebImageBytes(String url) async {
    for (var attempt = 0; ; attempt++) {
      try {
        final response = await _webImageDio.get<List<int>>(
          url,
          options: Options(
            headers: widget.requiresAuth
                ? ImmichHeaders.mediaHeaders(
                    token: widget.accessToken,
                    authMethod: widget.authMethod,
                  )
                : null,
            responseType: ResponseType.bytes,
          ),
        );
        final data = response.data;
        if (data == null || data.isEmpty) {
          throw const FormatException('No image bytes returned.');
        }
        return Uint8List.fromList(data);
      } catch (error) {
        if (!widget.retryPolicy.shouldRetry(attempt, error)) {
          rethrow;
        }
        await Future<void>.delayed(widget.retryPolicy.delayFor(attempt));
      }
    }
  }

  Widget _wrapImage(Widget child) {
    Widget current = child;

    if (widget.borderRadius != null) {
      current = ClipRRect(
        borderRadius: BorderRadius.circular(widget.borderRadius!),
        child: current,
      );
    }

    if (widget.heroTag != null) {
      current = Hero(tag: widget.heroTag!, child: current);
    }

    return RepaintBoundary(child: current);
  }

  _DecodeTargetSize _resolveDecodeSize(
    BuildContext context,
    BoxConstraints constraints,
  ) {
    final mediaQuery = MediaQuery.maybeOf(context);
    final devicePixelRatio = mediaQuery?.devicePixelRatio ?? 1.0;
    final decodeScaleCap = widget.fit == BoxFit.contain ? 1.5 : 1.15;
    final effectivePixelRatio = devicePixelRatio.clamp(1.0, decodeScaleCap);

    final width = constraints.maxWidth.isFinite
        ? constraints.maxWidth
        : mediaQuery?.size.width ?? 0;
    final height = constraints.maxHeight.isFinite
        ? constraints.maxHeight
        : mediaQuery?.size.height ?? 0;

    final scaledWidth = _scaledDimension(width, effectivePixelRatio);
    final scaledHeight = _scaledDimension(height, effectivePixelRatio);

    if (scaledWidth == null && scaledHeight == null) {
      return const _DecodeTargetSize();
    }

    if (scaledWidth == null) {
      return _DecodeTargetSize(cacheHeight: scaledHeight);
    }

    if (scaledHeight == null) {
      return _DecodeTargetSize(cacheWidth: scaledWidth);
    }

    return scaledWidth >= scaledHeight
        ? _DecodeTargetSize(cacheWidth: scaledWidth)
        : _DecodeTargetSize(cacheHeight: scaledHeight);
  }

  int? _scaledDimension(double logicalDimension, double pixelRatio) {
    if (logicalDimension <= 0 || !logicalDimension.isFinite) {
      return null;
    }

    return (logicalDimension * pixelRatio).round().clamp(64, 2560);
  }
}

class _DecodeTargetSize {
  const _DecodeTargetSize({this.cacheWidth, this.cacheHeight});

  final int? cacheWidth;
  final int? cacheHeight;
}

class _ImagePlaceholder extends StatelessWidget {
  const _ImagePlaceholder({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF020202), Color(0xFF090909)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(child: child),
    );
  }
}

class _MockAssetArt extends StatelessWidget {
  const _MockAssetArt({required this.imageUrl, required this.fit});

  final String imageUrl;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final uri = Uri.parse(imageUrl);
    final id = uri.pathSegments.isNotEmpty ? uri.pathSegments.last : 'asset';
    final palette = uri.queryParameters['palette'] ?? 'sea-glass';
    final variant = uri.queryParameters['variant'] ?? 'thumbnail';
    final colors = _paletteColors(palette);
    final isDisplay = variant == 'display';

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact =
            constraints.maxWidth < 140 || constraints.maxHeight < 140;
        final padding = compact
            ? Space.s12
            : (isDisplay ? Space.s40 : Space.s16);

        return DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: colors,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Positioned(
                top: isDisplay ? -40 : -20,
                right: isDisplay ? -10 : -20,
                child: Container(
                  width: compact ? 72 : (isDisplay ? 220 : 120),
                  height: compact ? 72 : (isDisplay ? 220 : 120),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(0x26FFFFFF),
                  ),
                ),
              ),
              Positioned(
                bottom: isDisplay ? -50 : -24,
                left: isDisplay ? -20 : -30,
                child: Container(
                  width: compact ? 88 : (isDisplay ? 260 : 140),
                  height: compact ? 88 : (isDisplay ? 260 : 140),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(0x1FFFFFFF),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.all(padding),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: compact ? Space.s8 : Space.s12,
                        vertical: Space.s8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0x33000000),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        palette.replaceAll('-', ' ').toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: ZoraColors.text,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                          fontSize: compact ? 8 : null,
                        ),
                      ),
                    ),
                    // The caption scales down rather than overflow when a
                    // hero flight or a short tile squeezes the artwork.
                    Expanded(
                      child: Align(
                        alignment: Alignment.bottomLeft,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.bottomLeft,
                          child: SizedBox(
                            width: (constraints.maxWidth - padding * 2).clamp(
                              1.0,
                              double.infinity,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.photo_camera_back_outlined,
                                  color: ZoraColors.text.withValues(
                                    alpha: 0.92,
                                  ),
                                  size: compact ? 20 : (isDisplay ? 56 : 28),
                                ),
                                SizedBox(
                                  height: compact
                                      ? Space.s8
                                      : (isDisplay ? Space.s24 : Space.s12),
                                ),
                                Text(
                                  'Scene ${id.split('-').last}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style:
                                      (isDisplay
                                              ? Theme.of(
                                                  context,
                                                ).textTheme.headlineLarge
                                              : Theme.of(
                                                  context,
                                                ).textTheme.titleMedium)
                                          ?.copyWith(
                                            color: ZoraColors.text,
                                            fontWeight: FontWeight.w800,
                                            fontSize: compact ? 11 : null,
                                          ),
                                ),
                                if (!compact) ...[
                                  SizedBox(
                                    height: isDisplay ? Space.s12 : Space.s8,
                                  ),
                                  Text(
                                    fit == BoxFit.contain
                                        ? 'Curated mock photo for fullscreen TV preview'
                                        : 'Curated mock photo',
                                    maxLines: isDisplay ? 2 : 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(
                                          color: ZoraColors.text.withValues(
                                            alpha: 0.88,
                                          ),
                                          height: 1.4,
                                        ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  List<Color> _paletteColors(String palette) {
    return switch (palette) {
      'sunrise' => const [
        Color(0xFFF48C6A),
        Color(0xFFF5C96B),
        Color(0xFFF7E7B1),
      ],
      'dusk' => const [Color(0xFF1F3B73), Color(0xFF4967A8), Color(0xFF8FA7E6)],
      'citrus' => const [
        Color(0xFFF97316),
        Color(0xFFFACC15),
        Color(0xFFFDE68A),
      ],
      'ember' => const [
        Color(0xFF7F1D1D),
        Color(0xFFB91C1C),
        Color(0xFFFCA5A5),
      ],
      'forest' => const [
        Color(0xFF0F766E),
        Color(0xFF15803D),
        Color(0xFF86EFAC),
      ],
      _ => const [Color(0xFF134E5E), Color(0xFF2B7A78), Color(0xFF8FE3CF)],
    };
  }
}
