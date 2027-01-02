import 'package:flutter/widgets.dart';

import '../foundations/zora_colors.dart';
import '../foundations/zora_layout.dart';

/// ZORA's TV focus treatment for media and other content that keeps its own
/// fill: the content grows slightly and gets a 2 dp ink ring drawn
/// [TvMetrics.focusRingOffset] outside its edge, with a dark halo so the ring
/// reads on bright photos too. Unfocused content is left untouched.
///
/// Controls (buttons, chips, rows) instead invert to the primary fill; see
/// `ZoraControlSurface`.
class ZoraFocusFrame extends StatelessWidget {
  const ZoraFocusFrame({
    super.key,
    required this.focused,
    required this.child,
    this.radius = Radii.control,
    this.scale = TvMetrics.cardFocusScale,
  });

  final bool focused;
  final Widget child;
  final double radius;
  final double scale;

  @override
  Widget build(BuildContext context) {
    const offset = TvMetrics.focusRingOffset;
    final duration = ZoraMotion.of(context, ZoraMotion.focus);
    Widget around(BoxDecoration decoration) => Positioned(
      left: -offset,
      top: -offset,
      right: -offset,
      bottom: -offset,
      child: IgnorePointer(
        child: AnimatedOpacity(
          opacity: focused ? 1 : 0,
          duration: duration,
          curve: ZoraMotion.standard,
          child: DecoratedBox(decoration: decoration),
        ),
      ),
    );
    final outline = BorderRadius.circular(radius + offset);
    return AnimatedScale(
      scale: focused ? scale : 1,
      duration: duration,
      curve: ZoraMotion.standard,
      child: Stack(
        clipBehavior: Clip.none,
        fit: StackFit.passthrough,
        children: [
          // A shadow also fills its box, so it goes behind the content: on
          // top it would darken what is focused.
          around(
            BoxDecoration(
              borderRadius: outline,
              boxShadow: const [
                BoxShadow(color: ZoraColors.focusHalo, blurRadius: 12),
              ],
            ),
          ),
          child,
          around(
            BoxDecoration(
              borderRadius: outline,
              border: Border.all(
                color: ZoraColors.focus,
                width: TvMetrics.focusRing,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The fill, border and ink of a ZORA control in a given TV state.
///
/// Focused (or hovered) controls invert to the primary fill so the one
/// focused element is the brightest thing on screen, readable from across the
/// room. Selected controls keep the selection surface plus a glyph supplied
/// by the caller (ZORA never signals selection by tone alone).
class ZoraControlColors {
  const ZoraControlColors({
    required this.fill,
    required this.ink,
    required this.border,
  });

  final Color fill;
  final Color ink;
  final Color border;

  static ZoraControlColors resolve({
    required bool focused,
    bool selected = false,
    bool primary = false,
    bool enabled = true,
    bool quiet = false,
  }) {
    if (!enabled) {
      return const ZoraControlColors(
        fill: ZoraColors.surface,
        ink: ZoraColors.textDisabled,
        border: ZoraColors.borderSubtle,
      );
    }
    if (focused || primary) {
      return const ZoraControlColors(
        fill: ZoraColors.primary,
        ink: ZoraColors.onPrimary,
        border: ZoraColors.primary,
      );
    }
    if (selected) {
      return const ZoraControlColors(
        fill: ZoraColors.surfaceStrong,
        ink: ZoraColors.text,
        border: ZoraColors.borderStrong,
      );
    }
    if (quiet) {
      return const ZoraControlColors(
        fill: ZoraColors.transparent,
        ink: ZoraColors.text,
        border: ZoraColors.transparent,
      );
    }
    return const ZoraControlColors(
      fill: ZoraColors.surfaceSubtle,
      ink: ZoraColors.text,
      border: ZoraColors.borderSubtle,
    );
  }
}

/// Paints a control's fill and border for [colors], animating between states,
/// and draws the offset focus ring on primary controls (whose fill does not
/// change on focus).
class ZoraControlSurface extends StatelessWidget {
  const ZoraControlSurface({
    super.key,
    required this.colors,
    required this.focused,
    required this.child,
    this.radius = Radii.control,
    this.padding,
    this.ringWhenFocused = false,
    this.scale = TvMetrics.focusScale,
    this.height,
    this.width,
  });

  final ZoraControlColors colors;
  final bool focused;
  final Widget child;
  final double radius;
  final EdgeInsetsGeometry? padding;
  final bool ringWhenFocused;
  final double scale;
  final double? height;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final duration = ZoraMotion.of(context, ZoraMotion.focus);
    final body = AnimatedContainer(
      duration: duration,
      curve: ZoraMotion.standard,
      height: height,
      width: width,
      padding: padding,
      decoration: BoxDecoration(
        color: colors.fill,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: colors.border),
      ),
      child: IconTheme.merge(
        data: IconThemeData(color: colors.ink, size: TvMetrics.iconSizeSmall),
        child: DefaultTextStyle.merge(
          style: TextStyle(color: colors.ink),
          child: child,
        ),
      ),
    );
    if (ringWhenFocused) {
      return ZoraFocusFrame(
        focused: focused,
        radius: radius,
        scale: scale,
        child: body,
      );
    }
    return AnimatedScale(
      scale: focused ? scale : 1,
      duration: duration,
      curve: ZoraMotion.standard,
      child: body,
    );
  }
}
