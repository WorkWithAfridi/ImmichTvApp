import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../design_system/foundations/zora_colors.dart';
import '../design_system/foundations/zora_typography.dart';
import 'tv_traversal_policy.dart';

/// Outlines the focused node with its debug label and region. Debug builds
/// only: `flutter run --dart-define=IMMICH_TV_FOCUS_DEBUG=true`.
class TvFocusDebug extends StatelessWidget {
  const TvFocusDebug({super.key, required this.child});

  final Widget child;

  static const enabled =
      kDebugMode && bool.fromEnvironment('IMMICH_TV_FOCUS_DEBUG');

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    return Stack(
      children: [
        child,
        IgnorePointer(
          child: ListenableBuilder(
            listenable: FocusManager.instance,
            builder: (context, _) {
              final focus = FocusManager.instance.primaryFocus;
              if (focus == null || focus.context == null) {
                return const SizedBox.shrink();
              }
              final rect = focus.rect;
              final region = TvTraversalPolicy.regionOf(focus);
              return Stack(
                children: [
                  Positioned.fromRect(
                    rect: rect,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border.all(color: ZoraColors.text, width: 2),
                      ),
                    ),
                  ),
                  Positioned(
                    left: rect.left,
                    top: math.max(0, rect.top - 18),
                    child: ColoredBox(
                      color: ZoraColors.text,
                      child: Text(
                        '${focus.debugLabel ?? '?'}'
                        '${region == null ? '' : ' · ${region.node.debugLabel}'}',
                        style: ZoraType.label.copyWith(
                          color: ZoraColors.onPrimary,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}
