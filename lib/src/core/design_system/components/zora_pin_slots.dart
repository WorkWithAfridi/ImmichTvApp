import 'package:flutter/material.dart';

import '../foundations/zora_colors.dart';
import '../foundations/zora_layout.dart';
import '../foundations/zora_typography.dart';

/// Masked digit slots for a PIN entered on the number pad. The next empty
/// slot gets a strong border so the position reads without colour.
class ZoraPinSlots extends StatelessWidget {
  const ZoraPinSlots({super.key, required this.filled, this.length = 4});

  final int filled;
  final int length;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$filled of $length digits entered',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < length; i++)
            Container(
              width: 44,
              height: 52,
              margin: const EdgeInsets.symmetric(horizontal: Space.s4),
              decoration: BoxDecoration(
                color: ZoraColors.surfaceSubtle,
                borderRadius: BorderRadius.circular(Radii.compact),
                border: Border.all(
                  color: i == filled
                      ? ZoraColors.borderStrong
                      : ZoraColors.borderSubtle,
                ),
              ),
              alignment: Alignment.center,
              child: i < filled
                  ? const Icon(Icons.circle, size: 12, color: ZoraColors.text)
                  : null,
            ),
        ],
      ),
    );
  }
}

/// A one-line error with a glyph, so the state does not rely on colour.
class ZoraInlineError extends StatelessWidget {
  const ZoraInlineError(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(
          Icons.error_outline_rounded,
          size: TvMetrics.iconSizeSmall,
          color: ZoraColors.negativeText,
        ),
        const SizedBox(width: Space.s8),
        Flexible(
          child: Text(
            message,
            style: ZoraType.secondary.copyWith(color: ZoraColors.negativeText),
          ),
        ),
      ],
    );
  }
}
