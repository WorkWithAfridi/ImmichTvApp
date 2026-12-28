import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/tv/tv_text_input.dart';

import '../domain/remote_command.dart';

/// Reads an optional repository so feature widgets can still be pumped in
/// isolation (for example in widget tests) without the full app provider tree.
T? maybeRemoteRepository<T extends Object>(BuildContext context) {
  try {
    return context.read<T>();
  } on ProviderNotFoundException {
    return null;
  }
}

/// Narrow app-level actions a paired phone is allowed to invoke.
///
/// Implementations must translate these into existing focus/intent/controller
/// actions. They must never accept raw key events, routes, or API calls.
abstract interface class RemoteActionHandler {
  bool navigate(RemoteDirection direction);
  bool select();
  bool back();
  bool insertText(String text);
  bool backspace();
  bool clearText();
  bool submitText();
  bool togglePlayback();
  bool seekBy(int seconds);
}

/// A player that opts in to remote playback commands while it is active.
abstract interface class RemotePlaybackTarget {
  bool get isRemotePlaybackAvailable;
  bool get supportsSeek => true;
  void togglePlayback();
  void seekBy(Duration delta);
}

/// Registry so the remote controller can reach only an active player.
class RemotePlaybackRegistry {
  final Set<RemotePlaybackTarget> _targets = <RemotePlaybackTarget>{};

  bool get hasTarget => _targets.isNotEmpty;

  void register(RemotePlaybackTarget target) => _targets.add(target);

  void unregister(RemotePlaybackTarget target) => _targets.remove(target);

  bool togglePlayback() {
    final target = _activeTarget;
    if (target == null) return false;
    target.togglePlayback();
    return true;
  }

  bool seekBy(Duration delta) {
    final target = _activeTarget;
    if (target == null || !target.supportsSeek) return false;
    target.seekBy(delta);
    return true;
  }

  RemotePlaybackTarget? get _activeTarget {
    for (final target in _targets) {
      if (target.isRemotePlaybackAvailable) return target;
    }
    return null;
  }
}

/// Default TV action adapter built on Flutter focus, intents, and controllers.
class FocusRemoteActionHandler implements RemoteActionHandler {
  const FocusRemoteActionHandler(this._playback);

  final RemotePlaybackRegistry _playback;

  FocusNode? get _focus => FocusManager.instance.primaryFocus;
  BuildContext? get _context => _focus?.context;

  @override
  bool navigate(RemoteDirection direction) {
    final focus = _focus;
    final context = focus?.context;
    if (focus == null || context == null) return false;
    final policy = FocusTraversalGroup.maybeOf(context);
    if (policy == null) return false;
    return policy.inDirection(focus, switch (direction) {
      RemoteDirection.up => TraversalDirection.up,
      RemoteDirection.down => TraversalDirection.down,
      RemoteDirection.left => TraversalDirection.left,
      RemoteDirection.right => TraversalDirection.right,
    });
  }

  @override
  bool select() {
    final context = _context;
    if (context == null) return false;
    return Actions.invoke(context, const ActivateIntent()) != null;
  }

  @override
  bool back() {
    final context = _context;
    if (context == null) return false;
    final navigator = Navigator.maybeOf(context);
    if (navigator == null) return false;
    // maybePop, not pop: screens such as Home handle Back with PopScope
    // (content -> rail -> Timeline -> exit), exactly as for the TV remote.
    unawaited(navigator.maybePop());
    return true;
  }

  @override
  bool insertText(String text) {
    // An on-screen keyboard (or its field) owns typing while it has focus, so
    // its length limit, digit filter and PIN auto-submit apply.
    final target = TvTextInput.targetFor(_focus);
    if (target != null) return target.insertText(text);

    final field = _textField;
    if (field == null) return false;
    final controller = field.controller;
    final oldValue = controller.value;
    final (start, end) = _selectionRange(oldValue);
    final inserted = oldValue.copyWith(
      text: oldValue.text.replaceRange(start, end, text),
      selection: TextSelection.collapsed(offset: start + text.length),
      composing: TextRange.empty,
    );
    // Run the field's own formatters (digits only, max length) and never let
    // a phone payload grow a field past the app-wide cap.
    var newValue = inserted;
    for (final formatter in field.formatters) {
      newValue = formatter.formatEditUpdate(oldValue, newValue);
    }
    if (newValue.text.length > _maxFieldLength) {
      newValue = LengthLimitingTextInputFormatter(
        _maxFieldLength,
      ).formatEditUpdate(oldValue, newValue);
    }
    if (newValue.text == oldValue.text) return false;
    controller.value = newValue;
    return true;
  }

  @override
  bool backspace() {
    final target = TvTextInput.targetFor(_focus);
    if (target != null) return target.backspace();

    final controller = _textField?.controller;
    if (controller == null) return false;
    final value = controller.value;
    var (start, end) = _selectionRange(value);
    if (start == end) {
      if (start == 0) return false;
      start = start - 1;
    }
    controller.value = TextEditingValue(
      text: value.text.replaceRange(start, end, ''),
      selection: TextSelection.collapsed(offset: start),
    );
    return true;
  }

  @override
  bool clearText() {
    final target = TvTextInput.targetFor(_focus);
    if (target != null) return target.clear();

    final controller = _textField?.controller;
    if (controller == null || controller.text.isEmpty) return false;
    controller.clear();
    return true;
  }

  @override
  bool submitText() {
    final target = TvTextInput.targetFor(_focus);
    if (target != null && target.submit()) return true;

    final context = _context;
    if (context == null) return false;
    final field = context.findAncestorWidgetOfExactType<TextField>();
    if (field?.controller != null && field?.onSubmitted != null) {
      field!.onSubmitted!(field.controller!.text);
      return true;
    }
    return select();
  }

  @override
  bool togglePlayback() => _playback.togglePlayback();

  @override
  bool seekBy(int seconds) => _playback.seekBy(Duration(seconds: seconds));

  static const _maxFieldLength = 4096;

  /// The caret range, appending when the field has no selection yet (a value
  /// set in code clears the selection).
  static (int, int) _selectionRange(TextEditingValue value) {
    final length = value.text.length;
    final selection = value.selection;
    if (!selection.isValid) return (length, length);
    return (selection.start.clamp(0, length), selection.end.clamp(0, length));
  }

  _FocusedField? get _textField {
    final context = _context;
    if (context == null) return null;
    final editable = context.findAncestorWidgetOfExactType<EditableText>();
    final field = context.findAncestorWidgetOfExactType<TextField>();
    final controller = editable?.controller ?? field?.controller;
    if (controller == null) return null;
    return _FocusedField(
      controller,
      editable?.inputFormatters ?? field?.inputFormatters ?? const [],
    );
  }
}

class _FocusedField {
  const _FocusedField(this.controller, this.formatters);

  final TextEditingController controller;
  final List<TextInputFormatter> formatters;
}
