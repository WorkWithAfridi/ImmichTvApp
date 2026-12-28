import 'package:flutter/widgets.dart';

/// Something on screen that accepts typed text: today the on-screen keyboard.
///
/// Every text source on TV goes through one of these, so the field's own
/// rules (maximum length, digits only, auto-submit when a PIN is complete)
/// apply the same way to the on-screen keys, a hardware or Bluetooth
/// keyboard, the remote's number keys, and a paired phone.
abstract interface class TvTextInputTarget {
  /// Inserts [text] at the caret. Returns false if nothing was accepted.
  bool insertText(String text);

  /// Deletes one character (or the selection) before the caret.
  bool backspace();

  /// Empties the field.
  bool clear();

  /// Runs the field's Done / Next action.
  bool submit();

  /// Identifies the field being filled (its controller), which can change
  /// while the same keyboard stays on screen.
  Object get field;

  /// The field hides what is typed (a password or PIN).
  bool get obscuresText;

  /// The field takes digits only.
  bool get isNumeric;
}

/// The text targets currently on screen, looked up by focus.
///
/// A target owns a set of focus nodes, typically the text field it fills and
/// the keys of its keyboard, and claims typing whenever one of them holds the
/// primary focus.
abstract final class TvTextInput {
  static final Map<TvTextInputTarget, bool Function(FocusNode)> _targets = {};

  /// Registers [target]; [owns] says whether a focused node belongs to it.
  static void register(
    TvTextInputTarget target,
    bool Function(FocusNode node) owns,
  ) {
    _targets[target] = owns;
  }

  static void unregister(TvTextInputTarget target) => _targets.remove(target);

  /// The target that owns [node], or the current primary focus.
  static TvTextInputTarget? targetFor([FocusNode? node]) {
    final focus = node ?? FocusManager.instance.primaryFocus;
    if (focus == null) return null;
    for (final entry in _targets.entries) {
      if (entry.value(focus)) return entry.key;
    }
    return null;
  }
}
