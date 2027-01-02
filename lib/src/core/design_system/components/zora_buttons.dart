import 'package:flutter/material.dart';

import '../../tv/tv_focusable.dart';
import '../foundations/zora_colors.dart';
import '../foundations/zora_layout.dart';
import '../foundations/zora_typography.dart';
import 'zora_focus_frame.dart';

enum ZoraButtonVariant {
  /// The one main action on a screen: inverse fill.
  primary,

  /// Other actions: subtle fill.
  secondary,

  /// Low-emphasis actions in dense groups: no fill until focused.
  quiet,
}

/// ZORA's TV button: 48 dp tall, focus inverts it to the primary fill and
/// grows it slightly. A busy button keeps its width and label and cannot be
/// activated twice.
class ZoraButton extends StatelessWidget {
  const ZoraButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.variant = ZoraButtonVariant.secondary,
    this.autofocus = false,
    this.focusNode,
    this.busy = false,
    this.expand = false,
    this.onFocusChange,
    this.revealOnFocus = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final ZoraButtonVariant variant;
  final bool autofocus;
  final FocusNode? focusNode;
  final bool busy;
  final bool expand;
  final ValueChanged<bool>? onFocusChange;

  /// See [TvFocusable.revealOnFocus].
  final bool revealOnFocus;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    return TvFocusable(
      autofocus: autofocus,
      focusNode: focusNode,
      enabled: onPressed != null,
      onPressed: enabled ? onPressed : () {},
      onFocusChange: onFocusChange,
      revealOnFocus: revealOnFocus,
      semanticLabel: label,
      builder: (context, state) {
        final colors = ZoraControlColors.resolve(
          focused: state.isActive,
          primary: variant == ZoraButtonVariant.primary,
          quiet: variant == ZoraButtonVariant.quiet,
          enabled: onPressed != null,
        );
        return ZoraControlSurface(
          colors: colors,
          focused: state.isActive,
          ringWhenFocused: variant == ZoraButtonVariant.primary,
          height: TvMetrics.controlHeight,
          padding: const EdgeInsets.symmetric(horizontal: Space.s24),
          child: Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (busy)
                SizedBox.square(
                  dimension: TvMetrics.iconSizeSmall,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: colors.ink,
                  ),
                )
              else if (icon != null)
                Icon(icon),
              if (busy || icon != null) const SizedBox(width: Space.s12),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ZoraType.control.copyWith(color: colors.ink),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// A square icon-only button with the same corners as [ZoraButton]. [label] names the action for screen readers and
/// is shown beside the icon while focused, so a remote user always knows what
/// the focused icon does.
class ZoraIconButton extends StatelessWidget {
  const ZoraIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.autofocus = false,
    this.focusNode,
    this.size = TvMetrics.controlHeight,
    this.onMedia = false,
    this.showLabelOnFocus = true,
    this.revealOnFocus = true,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool autofocus;
  final FocusNode? focusNode;
  final double size;

  /// Drawn over photos or video: uses a scrim fill instead of a surface.
  final bool onMedia;
  final bool showLabelOnFocus;

  /// See [TvFocusable.revealOnFocus].
  final bool revealOnFocus;

  @override
  Widget build(BuildContext context) {
    return TvFocusable(
      autofocus: autofocus,
      focusNode: focusNode,
      enabled: onPressed != null,
      onPressed: onPressed,
      revealOnFocus: revealOnFocus,
      semanticLabel: label,
      builder: (context, state) {
        final active = state.isActive;
        final colors = onMedia && !active && onPressed != null
            ? const ZoraControlColors(
                fill: ZoraColors.mediaScrim,
                ink: ZoraColors.onMedia,
                border: ZoraColors.transparent,
              )
            : ZoraControlColors.resolve(
                focused: active,
                enabled: onPressed != null,
              );
        final expanded = active && showLabelOnFocus;
        return ZoraControlSurface(
          colors: colors,
          focused: active,
          height: size,
          padding: EdgeInsets.symmetric(
            horizontal: expanded ? Space.s16 : (size - TvMetrics.iconSize) / 2,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: TvMetrics.iconSize, color: colors.ink),
              if (expanded) ...[
                const SizedBox(width: Space.s8),
                Text(
                  label,
                  style: ZoraType.control.copyWith(color: colors.ink),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// A selectable chip for filters and pickers (years, sort order, slideshow
/// options). Selected chips show a check glyph, so selection never depends on
/// tone alone. Same height and corners as [ZoraButton], so they line up.
class ZoraChip extends StatelessWidget {
  const ZoraChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onPressed,
    this.autofocus = false,
    this.focusNode,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback? onPressed;
  final bool autofocus;
  final FocusNode? focusNode;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return TvFocusable(
      autofocus: autofocus,
      focusNode: focusNode,
      enabled: onPressed != null,
      onPressed: onPressed,
      semanticLabel: label,
      builder: (context, state) {
        final colors = ZoraControlColors.resolve(
          focused: state.isActive,
          selected: selected,
          enabled: onPressed != null,
        );
        final glyph = selected ? Icons.check_rounded : icon;
        return Semantics(
          selected: selected,
          child: ZoraControlSurface(
            colors: colors,
            focused: state.isActive,
            height: TvMetrics.controlHeight,
            padding: const EdgeInsets.symmetric(horizontal: Space.s16),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (glyph != null) ...[
                  Icon(glyph, size: 18, color: colors.ink),
                  const SizedBox(width: Space.s8),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.fade,
                    style: ZoraType.control.copyWith(
                      color: colors.ink,
                      fontFeatures: ZoraType.figures,
                    ),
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
