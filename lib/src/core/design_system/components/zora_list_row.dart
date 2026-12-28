import 'package:flutter/material.dart';

import '../../tv/tv_focusable.dart';
import '../foundations/zora_colors.dart';
import '../foundations/zora_layout.dart';
import '../foundations/zora_typography.dart';
import 'zora_focus_frame.dart';

/// A focusable row for settings, menus and pickers: leading glyph, title,
/// optional supporting line and a trailing value. Focus inverts the row.
class ZoraListRow extends StatelessWidget {
  const ZoraListRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.value,
    this.onPressed,
    this.onLongPress,
    this.autofocus = false,
    this.focusNode,
    this.selected = false,
    this.destructive = false,
    this.onFocusChange,
  });

  final String title;
  final String? subtitle;
  final IconData? leading;

  /// A widget at the end of the row (a switch, a chevron).
  final Widget? trailing;

  /// A short current value shown at the end of the row (`5 s`, `On`).
  final String? value;
  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;
  final bool autofocus;
  final FocusNode? focusNode;
  final bool selected;

  /// Signs out, deletes local data and similar: shows a warning glyph.
  final bool destructive;
  final ValueChanged<bool>? onFocusChange;

  @override
  Widget build(BuildContext context) {
    return TvFocusable(
      autofocus: autofocus,
      focusNode: focusNode,
      enabled: onPressed != null,
      onPressed: onPressed,
      onLongPress: onLongPress,
      onFocusChange: onFocusChange,
      semanticLabel: subtitle == null ? title : '$title, $subtitle',
      builder: (context, state) {
        final colors = ZoraControlColors.resolve(
          focused: state.isActive,
          selected: selected,
          enabled: onPressed != null,
          quiet: true,
        );
        final secondary = state.isActive
            ? ZoraColors.onPrimary.withValues(alpha: 0.72)
            : ZoraColors.textSecondary;
        return Semantics(
          selected: selected,
          child: ZoraControlSurface(
            colors: colors,
            focused: state.isActive,
            scale: 1.02,
            padding: const EdgeInsets.symmetric(
              horizontal: Space.s16,
              vertical: Space.s12,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: TvMetrics.rowHeight - Space.s24,
              ),
              child: Row(
                children: [
                  if (leading != null || destructive) ...[
                    Icon(
                      destructive ? Icons.warning_amber_rounded : leading,
                      size: TvMetrics.iconSize,
                      color: colors.ink,
                    ),
                    const SizedBox(width: Space.s16),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ZoraType.title.copyWith(color: colors.ink),
                        ),
                        if (subtitle != null) ...[
                          const SizedBox(height: Space.s4),
                          Text(
                            subtitle!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: ZoraType.secondary.copyWith(
                              color: secondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (value != null) ...[
                    const SizedBox(width: Space.s16),
                    Text(
                      value!,
                      style: ZoraType.control.copyWith(
                        color: secondary,
                        fontFeatures: ZoraType.figures,
                      ),
                    ),
                  ],
                  if (selected && trailing == null) ...[
                    const SizedBox(width: Space.s12),
                    Icon(Icons.check_rounded, color: colors.ink),
                  ],
                  if (trailing != null) ...[
                    const SizedBox(width: Space.s12),
                    IconTheme.merge(
                      data: IconThemeData(color: colors.ink),
                      child: trailing!,
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A row that toggles an on/off setting. The switch position and the
/// `On` / `Off` word both carry the state.
class ZoraSwitchRow extends StatelessWidget {
  const ZoraSwitchRow({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.leading,
    this.autofocus = false,
    this.focusNode,
  });

  final String title;
  final String? subtitle;
  final IconData? leading;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final bool autofocus;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      toggled: value,
      child: ZoraListRow(
        title: title,
        subtitle: subtitle,
        leading: leading,
        autofocus: autofocus,
        focusNode: focusNode,
        value: value ? 'On' : 'Off',
        onPressed: onChanged == null ? null : () => onChanged!(!value),
        trailing: _ZoraSwitchGlyph(value: value),
      ),
    );
  }
}

class _ZoraSwitchGlyph extends StatelessWidget {
  const _ZoraSwitchGlyph({required this.value});

  final bool value;

  @override
  Widget build(BuildContext context) {
    final ink = IconTheme.of(context).color ?? ZoraColors.text;
    final duration = ZoraMotion.of(context, ZoraMotion.state);
    return AnimatedContainer(
      duration: duration,
      width: 44,
      height: 26,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: value ? ink : ZoraColors.transparent,
        borderRadius: BorderRadius.circular(Radii.pill),
        border: Border.all(color: ink, width: 2),
      ),
      child: AnimatedAlign(
        duration: duration,
        curve: ZoraMotion.standard,
        alignment: value ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: value ? _inverse(ink) : ink,
          ),
        ),
      ),
    );
  }

  static Color _inverse(Color ink) =>
      ink.computeLuminance() > 0.5 ? ZoraColors.onPrimary : ZoraColors.text;
}

/// A read-only row: a label and its value. It can take focus so a remote
/// can scroll to it and screen readers announce it, but it does nothing.
class ZoraInfoRow extends StatelessWidget {
  const ZoraInfoRow({
    super.key,
    required this.label,
    required this.value,
    this.leading,
  });

  final String label;
  final String value;
  final IconData? leading;

  @override
  Widget build(BuildContext context) {
    return TvFocusable(
      semanticLabel: '$label, $value',
      builder: (context, state) {
        final colors = ZoraControlColors.resolve(
          focused: state.isFocused,
          quiet: true,
        );
        final secondary = state.isFocused
            ? ZoraColors.onPrimary.withValues(alpha: 0.72)
            : ZoraColors.textSecondary;
        return ZoraControlSurface(
          colors: colors,
          focused: state.isFocused,
          scale: 1.02,
          padding: const EdgeInsets.symmetric(
            horizontal: Space.s16,
            vertical: Space.s12,
          ),
          child: Row(
            children: [
              if (leading != null) ...[
                Icon(leading, size: TvMetrics.iconSize, color: colors.ink),
                const SizedBox(width: Space.s16),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: ZoraType.secondary.copyWith(color: secondary),
                    ),
                    const SizedBox(height: Space.s4),
                    Text(
                      value,
                      style: ZoraType.title.copyWith(color: colors.ink),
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
}
