import 'package:flutter/widgets.dart';

import '../foundations/zora_colors.dart';

/// A static placeholder block in ZORA's skeleton role.
///
/// ZORA's calm motion profile has no continuous decoration, and a TV SoC
/// should not run one animation ticker per placeholder, so skeletons do not
/// shimmer. Screens pair them with a visible "Loading …" label.
class LoadingSkeleton extends StatelessWidget {
  const LoadingSkeleton({
    super.key,
    this.width,
    this.height,
    this.borderRadius = 12,
    this.baseColor = ZoraColors.skeleton,
    this.highlightColor = ZoraColors.skeleton,
    this.showBorder = false,
  });

  final double? width;
  final double? height;
  final double borderRadius;
  final Color baseColor;

  /// Kept for call-site compatibility; skeletons no longer animate.
  final Color highlightColor;
  final bool showBorder;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: baseColor,
          borderRadius: BorderRadius.circular(borderRadius),
          border: showBorder
              ? Border.all(color: ZoraColors.borderSubtle)
              : null,
        ),
      ),
    );
  }
}
