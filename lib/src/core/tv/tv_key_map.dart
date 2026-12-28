import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'tv_traversal_policy.dart';

/// Opens the focused item's secondary actions: Menu, gamepad Y or a long
/// select on a [TvFocusable] that has `onLongPress`.
class TvMenuIntent extends Intent {
  const TvMenuIntent();
}

/// Back from keys that the platform does not already turn into a route pop:
/// Escape on keyboards and gamepad B. The remote's Back button arrives as a
/// route pop, so screens handle both through `PopScope`.
class TvBackIntent extends Intent {
  const TvBackIntent();
}

/// Whether [key] activates the focused control (select / OK, Enter, A).
bool isTvSelectKey(LogicalKeyboardKey key) =>
    key == LogicalKeyboardKey.select ||
    key == LogicalKeyboardKey.enter ||
    key == LogicalKeyboardKey.numpadEnter ||
    key == LogicalKeyboardKey.gameButtonA ||
    key == LogicalKeyboardKey.space;

/// The remote key map and focus policy, installed once at the app root
/// (docs/architecture/tv-focus.md). Below it every screen gets directional
/// D-pad focus with region memory ([TvTraversalPolicy]), select / Enter / A
/// activation, Menu / Y actions, and Escape / B as Back.
class TvKeyMap extends StatelessWidget {
  const TvKeyMap({super.key, required this.child});

  final Widget child;

  static const shortcuts = <ShortcutActivator, Intent>{
    SingleActivator(LogicalKeyboardKey.arrowUp): DirectionalFocusIntent(
      TraversalDirection.up,
    ),
    SingleActivator(LogicalKeyboardKey.arrowDown): DirectionalFocusIntent(
      TraversalDirection.down,
    ),
    SingleActivator(LogicalKeyboardKey.arrowLeft): DirectionalFocusIntent(
      TraversalDirection.left,
    ),
    SingleActivator(LogicalKeyboardKey.arrowRight): DirectionalFocusIntent(
      TraversalDirection.right,
    ),
    SingleActivator(LogicalKeyboardKey.select): ActivateIntent(),
    SingleActivator(LogicalKeyboardKey.gameButtonA): ActivateIntent(),
    SingleActivator(LogicalKeyboardKey.contextMenu): TvMenuIntent(),
    SingleActivator(LogicalKeyboardKey.gameButtonY): TvMenuIntent(),
    SingleActivator(LogicalKeyboardKey.gameButtonB): TvBackIntent(),
    SingleActivator(LogicalKeyboardKey.escape): TvBackIntent(),
  };

  @override
  Widget build(BuildContext context) {
    return Shortcuts(
      shortcuts: shortcuts,
      child: Actions(
        actions: <Type, Action<Intent>>{
          TvBackIntent: CallbackAction<TvBackIntent>(
            onInvoke: (_) {
              final focused = FocusManager.instance.primaryFocus?.context;
              final navigator = focused == null
                  ? null
                  : Navigator.maybeOf(focused);
              if (navigator != null) unawaited(navigator.maybePop());
              return null;
            },
          ),
        },
        child: FocusTraversalGroup(policy: TvTraversalPolicy(), child: child),
      ),
    );
  }
}
