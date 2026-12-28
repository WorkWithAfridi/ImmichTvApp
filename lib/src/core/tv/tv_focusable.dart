import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../design_system/foundations/zora_layout.dart';
import 'tv_key_map.dart';

/// What a [TvFocusable] builder needs to draw its state.
class TvFocusableState {
  const TvFocusableState({
    required this.isFocused,
    required this.isHovered,
    required this.enabled,
    this.isPressed = false,
  });

  final bool isFocused;
  final bool isHovered;
  final bool enabled;
  final bool isPressed;

  /// Focused or hovered: the state that gets the ZORA focus treatment.
  bool get isActive => enabled && (isFocused || isHovered);
}

/// The one actionable element on TV. Every focusable control in the app is
/// built on this (or on a ZORA component that uses it), so remote, keyboard,
/// pointer and touch all behave the same:
///
/// * Select / OK, Enter, Space and gamepad A activate on key **release**, as
///   Android TV does. Holding select for [TvMetrics.longSelect] runs
///   [onLongPress] instead, and Menu or gamepad Y run it too.
/// * Gaining focus scrolls the element fully into view.
/// * Disabled elements are skipped by traversal and cannot take focus.
///
/// Adapted from ARIA's `TvFocusable` (StillWave `tv_focus.dart`).
class TvFocusable extends StatefulWidget {
  const TvFocusable({
    super.key,
    required this.builder,
    this.onPressed,
    this.onLongPress,
    this.onRepeat,
    this.autofocus = false,
    this.enabled = true,
    this.mouseCursor = SystemMouseCursors.click,
    this.onFocusChange,
    this.focusNode,
    this.semanticLabel,
    this.scrollAlignment = 0.5,
    this.revealOnFocus = true,
  });

  final Widget Function(BuildContext context, TvFocusableState state) builder;
  final VoidCallback? onPressed;

  /// Secondary actions: long select, Menu or gamepad Y.
  final VoidCallback? onLongPress;

  /// Runs on every key repeat while select is held, for controls such as
  /// backspace that repeat on a long press. When it has fired, releasing
  /// select does not also run [onPressed].
  final VoidCallback? onRepeat;
  final bool autofocus;
  final bool enabled;
  final MouseCursor mouseCursor;
  final ValueChanged<bool>? onFocusChange;
  final FocusNode? focusNode;

  /// Read by screen readers when the content has no text of its own.
  final String? semanticLabel;

  /// Where the element lands in its scroll view when it gains focus.
  final double scrollAlignment;

  /// Whether gaining focus scrolls the element into view. Lists that manage
  /// their own scrolling (shelves, grids) turn this off.
  final bool revealOnFocus;

  @override
  State<TvFocusable> createState() => _TvFocusableState();
}

class _TvFocusableState extends State<TvFocusable> {
  bool _isFocused = false;
  bool _isHovered = false;
  bool _isPressed = false;
  bool _longFired = false;
  bool _repeated = false;
  Timer? _longTimer;

  bool get _interactive => widget.enabled && widget.onPressed != null;

  void _activate() {
    if (!mounted || !_interactive) return;
    // Run after the key event finishes dispatching so a handler that changes
    // routes or focus never sees a half-handled event.
    scheduleMicrotask(() {
      if (mounted && _interactive) widget.onPressed?.call();
    });
  }

  void _menu() {
    if (!mounted || !widget.enabled) return;
    widget.onLongPress?.call();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (!isTvSelectKey(event.logicalKey) || !_interactive) {
      return KeyEventResult.ignored;
    }
    if (event is KeyDownEvent) {
      _longTimer?.cancel();
      _longFired = false;
      _repeated = false;
      setState(() => _isPressed = true);
      if (widget.onLongPress != null) {
        _longTimer = Timer(TvMetrics.longSelect, () {
          if (!mounted || !_isPressed) return;
          _longFired = true;
          setState(() => _isPressed = false);
          _menu();
        });
      }
      return KeyEventResult.handled;
    }
    if (event is KeyRepeatEvent) {
      final onRepeat = widget.onRepeat;
      if (onRepeat != null && _isPressed && !_longFired) {
        _repeated = true;
        onRepeat();
      }
      return KeyEventResult.handled;
    }
    if (event is KeyUpEvent) {
      _longTimer?.cancel();
      final activate = _isPressed && !_longFired && !_repeated;
      _repeated = false;
      _longFired = false;
      if (_isPressed) setState(() => _isPressed = false);
      if (activate) _activate();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _onFocusChange(bool focused) {
    if (_isFocused != focused) setState(() => _isFocused = focused);
    widget.onFocusChange?.call(focused);
    if (!focused) {
      _longTimer?.cancel();
      if (_isPressed) setState(() => _isPressed = false);
      return;
    }
    if (!widget.revealOnFocus) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_isFocused) return;
      final scrollable = Scrollable.maybeOf(context);
      if (scrollable == null) return;
      unawaited(
        Scrollable.ensureVisible(
          context,
          alignment: widget.scrollAlignment,
          alignmentPolicy: ScrollPositionAlignmentPolicy.explicit,
          duration: ZoraMotion.of(context, ZoraMotion.state),
          curve: ZoraMotion.standard,
        ),
      );
    });
  }

  @override
  void didUpdateWidget(covariant TvFocusable oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_interactive && _isPressed) _isPressed = false;
  }

  @override
  void dispose() {
    _longTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final interactive = _interactive;
    final state = TvFocusableState(
      isFocused: _isFocused,
      isHovered: _isHovered,
      enabled: interactive,
      isPressed: _isPressed,
    );
    return Semantics(
      button: true,
      enabled: interactive,
      focusable: interactive,
      focused: _isFocused,
      label: widget.semanticLabel,
      onTap: interactive ? widget.onPressed : null,
      onLongPress: widget.onLongPress,
      child: Actions(
        actions: <Type, Action<Intent>>{
          if (interactive) ...{
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) {
                _activate();
                return null;
              },
            ),
            ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
              onInvoke: (_) {
                _activate();
                return null;
              },
            ),
          },
          if (widget.onLongPress != null)
            TvMenuIntent: CallbackAction<TvMenuIntent>(
              onInvoke: (_) {
                _menu();
                return null;
              },
            ),
        },
        child: Focus(
          focusNode: widget.focusNode,
          autofocus: widget.autofocus,
          canRequestFocus: interactive,
          skipTraversal: !interactive,
          onKeyEvent: _onKey,
          onFocusChange: _onFocusChange,
          child: MouseRegion(
            cursor: interactive ? widget.mouseCursor : MouseCursor.defer,
            onEnter: (_) {
              if (!_isHovered) setState(() => _isHovered = true);
            },
            onExit: (_) {
              if (_isHovered) setState(() => _isHovered = false);
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: interactive ? widget.onPressed : null,
              onLongPress: widget.onLongPress,
              child: widget.builder(context, state),
            ),
          ),
        ),
      ),
    );
  }
}
