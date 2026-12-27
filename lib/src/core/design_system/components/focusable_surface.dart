import 'package:flutter/material.dart';

import '../foundations/app_focus_decoration.dart';
import '../../tv/tv_focusable.dart';
import '../foundations/zora_colors.dart';
import '../foundations/zora_layout.dart';

class FocusableSurface extends StatefulWidget {
  const FocusableSurface({
    super.key,
    required this.child,
    this.onPressed,
    this.autofocus = false,
    this.width,
    this.padding = const EdgeInsets.all(20),
    this.borderRadius = Radii.card,
    this.backgroundColor = ZoraColors.surfaceRaised,
    this.borderColor = ZoraColors.borderSubtle,
  });

  final Widget child;
  final VoidCallback? onPressed;
  final bool autofocus;
  final double? width;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final Color backgroundColor;
  final Color borderColor;

  @override
  State<FocusableSurface> createState() => _FocusableSurfaceState();
}

class _FocusableSurfaceState extends State<FocusableSurface> {
  @override
  Widget build(BuildContext context) {
    final interactive = widget.onPressed != null;
    return TvFocusable(
      autofocus: widget.autofocus,
      enabled: interactive,
      onPressed: widget.onPressed,
      builder: (_, state) {
        final activeBackgroundColor =
            Color.lerp(widget.backgroundColor, ZoraColors.text, 0.04) ??
            widget.backgroundColor;

        return AnimatedContainer(
          duration: ZoraMotion.state,
          curve: Curves.easeOutCubic,
          width: widget.width,
          padding: widget.padding,
          decoration: AppFocusDecoration.surface(
            isFocused: state.isFocused,
            isActive: state.isActive,
            backgroundColor: widget.backgroundColor,
            activeBackgroundColor: activeBackgroundColor,
            borderRadius: BorderRadius.circular(widget.borderRadius),
          ),
          child: widget.child,
        );
      },
    );
  }
}
