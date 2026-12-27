import 'package:flutter/widgets.dart';

import '../design_system/foundations/zora_layout.dart';

/// Lays the TV experience out on a canvas that is always
/// [TvMetrics.canvasWidth] logical pixels wide, then scales it to the window.
///
/// An Android TV at 720p, 1080p or 4K reports a 960 dp wide window, so there
/// the canvas scales by 960 / canvasWidth. Web, desktop and tablet windows of
/// any size get the same 10-foot proportions instead of an enlarged tablet
/// layout.
/// The media query is rewritten to match, so images decode at the size they
/// are shown and text stays sharp.
class TvCanvas extends StatelessWidget {
  const TvCanvas({
    super.key,
    required this.child,
    this.width = TvMetrics.canvasWidth,
  });

  final Widget child;
  final double width;

  /// The scale between the canvas and the window for [windowWidth].
  static double scaleFor(
    double windowWidth, {
    double width = TvMetrics.canvasWidth,
  }) => windowWidth <= 0 ? 1 : windowWidth / width;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final zoom = scaleFor(media.size.width, width: width);
    if ((zoom - 1).abs() < 0.001) return child;
    final size = Size(width, media.size.height / zoom);
    return ClipRect(
      child: FittedBox(
        fit: BoxFit.fill,
        alignment: Alignment.topLeft,
        child: SizedBox.fromSize(
          size: size,
          child: MediaQuery(
            data: media.copyWith(
              size: size,
              devicePixelRatio: media.devicePixelRatio * zoom,
              padding: media.padding / zoom,
              viewPadding: media.viewPadding / zoom,
              viewInsets: media.viewInsets / zoom,
              systemGestureInsets: media.systemGestureInsets / zoom,
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
