import 'package:flutter/widgets.dart';

export '../tokens/studio_tokens.dart' show Radii, Space, StudioMotion;

/// The TV adaptation of ZORA's geometry (docs/design/tokens.json → `tv`).
/// Values are logical dp on the 1280 × 720 TV canvas that `TvCanvas` keeps
/// constant across 720p, 1080p, 4K and desktop windows. Android TVs report a
/// 960 dp window, so the canvas draws everything at 960 / 1280 = 0.75 scale.
abstract final class TvMetrics {
  static const canvasWidth = 1280.0;

  /// Screen margins: 2.5 % of the canvas wide, about 2.8 % tall. Current TVs
  /// do not overscan, so the old 5 % title-safe margin only wasted the edges.
  /// Backgrounds bleed past these, and scrolling content runs to the bottom
  /// edge, ending with [scrollEnd] of padding.
  static const safeHorizontal = 32.0;
  static const safeVertical = 20.0;
  static const safe = EdgeInsets.symmetric(
    horizontal: safeHorizontal,
    vertical: safeVertical,
  );

  /// The right margin of the main content: a grid's own inset makes up the
  /// rest of [safeHorizontal]. Horizontal rows bleed this far to the edge.
  static const contentRight = safeHorizontal - 8.0;

  /// Padding after the last item of a list that scrolls to the screen edge.
  static const scrollEnd = safeVertical + 8.0;

  static const controlHeight = 48.0;
  static const rowHeight = 56.0;
  static const iconSize = 24.0;
  static const iconSizeSmall = 20.0;

  static const railCollapsed = 72.0;
  static const railExpanded = 248.0;

  static const gridGap = 12.0;
  static const gridColumns = 6;
  static const sectionGap = 32.0;

  /// Home's opening view: the space its text takes, leaving the first shelf
  /// in sight below, and the photo that fades out behind that shelf.
  static const heroHeight = 480.0;
  static const heroBackdropHeight = 680.0;
  static const heroTextWidth = 640.0;

  static const focusScale = 1.04;
  static const cardFocusScale = 1.06;
  static const focusRing = 2.0;
  static const focusRingOffset = 3.0;

  /// Holding select this long opens an item's secondary actions.
  static const longSelect = Duration(milliseconds: 500);
}

/// ZORA motion for TV: calm profile, no overshoot, short focus moves.
abstract final class ZoraMotion {
  static const focus = Duration(milliseconds: 120);
  static const press = Duration(milliseconds: 100);
  static const state = Duration(milliseconds: 180);
  static const navigation = Duration(milliseconds: 250);
  static const large = Duration(milliseconds: 350);
  static const Curve standard = Cubic(0.4, 0.0, 0.2, 1.0);
  static const Curve enter = Cubic(0.0, 0.0, 0.2, 1.0);
  static const Curve exit = Cubic(0.4, 0.0, 1.0, 1.0);

  /// [duration], or zero when the platform asks for reduced motion.
  static Duration of(BuildContext context, Duration duration) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false
      ? Duration.zero
      : duration;
}
