import 'package:flutter/material.dart';
import '../foundations/zora_colors.dart';
import '../foundations/zora_layout.dart';


class ShortcutHint extends StatelessWidget {
  const ShortcutHint({
    super.key,
    required this.label,
    this.size = ShortcutHintSize.medium,
  });

  final String label;
  final ShortcutHintSize size;

  @override
  Widget build(BuildContext context) {
    final horizontalPadding = size == ShortcutHintSize.large
        ? Space.s16
        : Space.s12;
    final verticalPadding = size == ShortcutHintSize.large
        ? Space.s12
        : Space.s8;
    final textStyle = size == ShortcutHintSize.large
        ? Theme.of(context).textTheme.titleSmall
        : Theme.of(context).textTheme.labelMedium;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: horizontalPadding,
        vertical: verticalPadding,
      ),
      decoration: BoxDecoration(
        color: ZoraColors.surfaceRaised,
        borderRadius: BorderRadius.circular(Radii.pill),
        border: Border.all(color: ZoraColors.borderSubtle),
      ),
      child: Text(
        label,
        style: textStyle?.copyWith(
          color: ZoraColors.textSecondary,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}

enum ShortcutHintSize { medium, large }
