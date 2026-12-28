import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'tv_key_map.dart';

/// Remote keys for a single-line text field. Wrap the `TextField` whose
/// [focusNode] this is.
///
/// * Read-only (filled by an `OnScreenKeyboard`): Down or Select moves to the
///   keyboard's [keyboardFocusNode], Enter on a hardware keyboard runs
///   [onSubmitted], and the other arrows move focus. There is no caret to move
///   with a remote.
/// * Editable (system keyboard): Left / Right move the caret, Up / Down leave
///   the field, as a single-line field does on Android TV.
///
/// Without this, Flutter's text field turns arrow keys into caret moves and
/// focus never leaves the field.
class TvTextFieldKeys extends StatelessWidget {
  const TvTextFieldKeys({
    super.key,
    required this.focusNode,
    required this.readOnly,
    required this.child,
    this.keyboardFocusNode,
    this.onSubmitted,
  });

  final FocusNode focusNode;
  final bool readOnly;
  final FocusNode? keyboardFocusNode;
  final VoidCallback? onSubmitted;
  final Widget child;

  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (readOnly) {
      final isEnter =
          key == LogicalKeyboardKey.enter ||
          key == LogicalKeyboardKey.numpadEnter;
      if (isEnter && onSubmitted != null) {
        if (event is KeyDownEvent) onSubmitted!();
        return KeyEventResult.handled;
      }
      final keyboard = keyboardFocusNode;
      if (keyboard != null &&
          (key == LogicalKeyboardKey.arrowDown || isTvSelectKey(key))) {
        if (event is KeyDownEvent) keyboard.requestFocus();
        return KeyEventResult.handled;
      }
      return _moveFocus(key, horizontal: true);
    }
    return _moveFocus(key, horizontal: false);
  }

  KeyEventResult _moveFocus(
    LogicalKeyboardKey key, {
    required bool horizontal,
  }) {
    final direction = switch (key) {
      LogicalKeyboardKey.arrowUp => TraversalDirection.up,
      LogicalKeyboardKey.arrowDown => TraversalDirection.down,
      LogicalKeyboardKey.arrowLeft when horizontal => TraversalDirection.left,
      LogicalKeyboardKey.arrowRight when horizontal => TraversalDirection.right,
      _ => null,
    };
    if (direction == null) return KeyEventResult.ignored;
    focusNode.focusInDirection(direction);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: _onKey,
      child: child,
    );
  }
}
