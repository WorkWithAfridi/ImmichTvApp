import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/design_system/components/zora_buttons.dart';
import '../../../core/design_system/foundations/zora_colors.dart';
import '../../../core/design_system/foundations/zora_layout.dart';
import '../../../core/design_system/foundations/zora_typography.dart';
import '../domain/pairing_service.dart';
import '../domain/remote_command.dart';

/// Touch-first controls for a phone paired with an Immich TV, matching the
/// browser companion: a circular pad (tap, hold to repeat, or swipe), and a
/// keyboard that mirrors typing into the TV's focused field as you type.
///
/// The dashboard is transport-neutral: the caller owns the connection and
/// turns these callbacks into commands.
class PhoneRemoteDashboard extends StatefulWidget {
  const PhoneRemoteDashboard({
    super.key,
    required this.connectionLabel,
    required this.textEntry,
    required this.onNavigate,
    required this.onSelect,
    required this.onBack,
    required this.onTextChanged,
    required this.onClearText,
    required this.onSubmitText,
    this.message,
    this.onDisconnect,
    this.onTogglePlayback,
    this.onSeekBackward,
    this.onSeekForward,
  });

  final String connectionLabel;

  /// The TV's focused text field; the keyboard card shows while active.
  final TextEntryStatus textEntry;
  final ValueChanged<RemoteDirection> onNavigate;
  final VoidCallback onSelect;
  final VoidCallback onBack;

  /// The whole phone field, after each change.
  final ValueChanged<String> onTextChanged;
  final VoidCallback onClearText;
  final VoidCallback onSubmitText;

  /// A problem to show under the controls.
  final String? message;
  final VoidCallback? onDisconnect;
  final VoidCallback? onTogglePlayback;
  final VoidCallback? onSeekBackward;
  final VoidCallback? onSeekForward;

  @override
  State<PhoneRemoteDashboard> createState() => _PhoneRemoteDashboardState();
}

class _PhoneRemoteDashboardState extends State<PhoneRemoteDashboard> {
  final TextEditingController _text = TextEditingController();
  final FocusNode _textFocus = FocusNode(debugLabel: 'phone-remote-text');

  @override
  void didUpdateWidget(covariant PhoneRemoteDashboard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final entry = widget.textEntry;
    // A new TV field starts a fresh edit; leaving text entry clears it.
    if (!entry.active || entry.field != oldWidget.textEntry.field) {
      _text.clear();
    }
    if (!entry.active && oldWidget.textEntry.active) _textFocus.unfocus();
  }

  @override
  void dispose() {
    _text.dispose();
    _textFocus.dispose();
    super.dispose();
  }

  void _clear() {
    _text.clear();
    widget.onClearText();
  }

  void _submit() {
    widget.onSubmitText();
    _textFocus.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.textEntry;
    return ColoredBox(
      color: ZoraColors.canvas,
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                Space.s16,
                Space.s8,
                Space.s16,
                Space.s24,
              ),
              children: [
                _Header(label: widget.connectionLabel),
                const SizedBox(height: Space.s20),
                if (entry.active) ...[
                  _KeyboardCard(
                    controller: _text,
                    focusNode: _textFocus,
                    entry: entry,
                    onChanged: widget.onTextChanged,
                    onClear: _clear,
                    onSubmit: _submit,
                  ),
                  const SizedBox(height: Space.s16),
                ],
                Center(
                  child: _TouchPad(
                    onNavigate: widget.onNavigate,
                    onSelect: widget.onSelect,
                  ),
                ),
                const SizedBox(height: Space.s8),
                Text(
                  'Tap, hold to repeat, or swipe on the pad.',
                  textAlign: TextAlign.center,
                  style: ZoraType.secondary.copyWith(
                    color: ZoraColors.textMuted,
                  ),
                ),
                const SizedBox(height: Space.s20),
                Row(
                  children: [
                    Expanded(
                      child: ZoraButton(
                        label: 'Back',
                        icon: Icons.arrow_back_rounded,
                        expand: true,
                        onPressed: widget.onBack,
                      ),
                    ),
                    if (widget.onTogglePlayback != null) ...[
                      const SizedBox(width: Space.s8),
                      Expanded(
                        child: ZoraButton(
                          label: 'Play',
                          icon: Icons.play_arrow_rounded,
                          expand: true,
                          onPressed: widget.onTogglePlayback,
                        ),
                      ),
                    ],
                  ],
                ),
                if (widget.onSeekBackward != null ||
                    widget.onSeekForward != null) ...[
                  const SizedBox(height: Space.s8),
                  Row(
                    children: [
                      if (widget.onSeekBackward != null)
                        Expanded(
                          child: ZoraButton(
                            label: '−10 s',
                            icon: Icons.replay_10_rounded,
                            expand: true,
                            onPressed: widget.onSeekBackward,
                          ),
                        ),
                      if (widget.onSeekBackward != null &&
                          widget.onSeekForward != null)
                        const SizedBox(width: Space.s8),
                      if (widget.onSeekForward != null)
                        Expanded(
                          child: ZoraButton(
                            label: '+10 s',
                            icon: Icons.forward_10_rounded,
                            expand: true,
                            onPressed: widget.onSeekForward,
                          ),
                        ),
                    ],
                  ),
                ],
                if (widget.message case final message?) ...[
                  const SizedBox(height: Space.s16),
                  Text(
                    '! $message',
                    textAlign: TextAlign.center,
                    style: ZoraType.secondary.copyWith(color: ZoraColors.text),
                  ),
                ],
                if (widget.onDisconnect != null) ...[
                  const SizedBox(height: Space.s16),
                  Center(
                    child: ZoraButton(
                      label: 'Disconnect',
                      icon: Icons.link_off_rounded,
                      variant: ZoraButtonVariant.quiet,
                      onPressed: widget.onDisconnect,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Connected to $label',
      excludeSemantics: true,
      child: Row(
        children: [
          Text(
            'CONNECTED TO',
            style: ZoraType.overline.copyWith(color: ZoraColors.textMuted),
          ),
          const SizedBox(width: Space.s8),
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: Space.s12,
                vertical: Space.s4,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(Radii.pill),
                border: Border.all(color: ZoraColors.borderStrong),
              ),
              child: Text(
                '● $label',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ZoraType.label.copyWith(color: ZoraColors.text),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _KeyboardCard extends StatelessWidget {
  const _KeyboardCard({
    required this.controller,
    required this.focusNode,
    required this.entry,
    required this.onChanged,
    required this.onClear,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final TextEntryStatus entry;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: 'Type on TV',
      child: Container(
        padding: const EdgeInsets.all(Space.s16),
        decoration: BoxDecoration(
          color: ZoraColors.surface,
          borderRadius: BorderRadius.circular(Radii.card),
          border: Border.all(color: ZoraColors.borderStrong),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'TYPING ON TV',
                    style: ZoraType.overline.copyWith(
                      color: ZoraColors.textMuted,
                    ),
                  ),
                ),
                Text(
                  entry.obscured ? 'Hidden' : 'Live',
                  style: ZoraType.secondary.copyWith(
                    color: ZoraColors.textMuted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: Space.s8),
            TextField(
              key: const ValueKey('phone-remote-text'),
              controller: controller,
              focusNode: focusNode,
              obscureText: entry.obscured,
              autocorrect: !entry.obscured,
              enableSuggestions: !entry.obscured,
              keyboardType: entry.numeric
                  ? TextInputType.number
                  : TextInputType.text,
              inputFormatters: [
                LengthLimitingTextInputFormatter(RemoteCommand.maxTextLength),
              ],
              textInputAction: TextInputAction.done,
              onChanged: onChanged,
              onSubmitted: (_) => onSubmit(),
              decoration: const InputDecoration(
                hintText: 'Type here; it appears on the TV',
              ),
            ),
            const SizedBox(height: Space.s12),
            Row(
              children: [
                Expanded(
                  child: ZoraButton(
                    label: 'Clear',
                    expand: true,
                    onPressed: onClear,
                  ),
                ),
                const SizedBox(width: Space.s8),
                Expanded(
                  child: ZoraButton(
                    label: 'Done',
                    variant: ZoraButtonVariant.primary,
                    expand: true,
                    onPressed: onSubmit,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

enum _PadKey { up, down, left, right, ok }

/// A round pad: tap an arrow or OK, hold an arrow to repeat, or swipe
/// anywhere on it like a touchpad, one step per swipe length.
class _TouchPad extends StatefulWidget {
  const _TouchPad({required this.onNavigate, required this.onSelect});

  final ValueChanged<RemoteDirection> onNavigate;
  final VoidCallback onSelect;

  @override
  State<_TouchPad> createState() => _TouchPadState();
}

class _TouchPadState extends State<_TouchPad> {
  static const _holdDelay = Duration(milliseconds: 420);
  static const _holdRepeat = Duration(milliseconds: 160);
  static const _swipeStart = 28.0;
  static const _swipeStep = 56.0;

  int? _pointer;
  _PadKey? _pressed;
  Offset _origin = Offset.zero;
  bool _swiping = false;
  bool _repeated = false;
  Timer? _hold;
  Timer? _repeat;

  @override
  void dispose() {
    _endHold();
    super.dispose();
  }

  void _endHold() {
    _hold?.cancel();
    _repeat?.cancel();
    _hold = null;
    _repeat = null;
  }

  _PadKey _keyAt(Offset position, double size) {
    final center = Offset(size / 2, size / 2);
    final delta = position - center;
    if (delta.distance < size * 0.18) return _PadKey.ok;
    final angle = math.atan2(delta.dy, delta.dx);
    if (angle.abs() <= math.pi / 4) return _PadKey.right;
    if (angle.abs() >= 3 * math.pi / 4) return _PadKey.left;
    return angle > 0 ? _PadKey.down : _PadKey.up;
  }

  void _activate(_PadKey key) {
    HapticFeedback.selectionClick();
    switch (key) {
      case _PadKey.ok:
        widget.onSelect();
      case _PadKey.up:
        widget.onNavigate(RemoteDirection.up);
      case _PadKey.down:
        widget.onNavigate(RemoteDirection.down);
      case _PadKey.left:
        widget.onNavigate(RemoteDirection.left);
      case _PadKey.right:
        widget.onNavigate(RemoteDirection.right);
    }
  }

  void _onDown(PointerDownEvent event, double size) {
    if (_pointer != null) return;
    final key = _keyAt(event.localPosition, size);
    setState(() {
      _pointer = event.pointer;
      _pressed = key;
      _origin = event.localPosition;
      _swiping = false;
      _repeated = false;
    });
    if (key != _PadKey.ok) {
      _hold = Timer(_holdDelay, () {
        _repeated = true;
        _activate(key);
        _repeat = Timer.periodic(_holdRepeat, (_) => _activate(key));
      });
    }
  }

  void _onMove(PointerMoveEvent event) {
    if (event.pointer != _pointer || _repeated) return;
    final delta = event.localPosition - _origin;
    if (delta.distance < (_swiping ? _swipeStep : _swipeStart)) return;
    if (!_swiping) {
      _endHold();
      setState(() {
        _swiping = true;
        _pressed = null;
      });
    }
    _activate(
      delta.dx.abs() > delta.dy.abs()
          ? (delta.dx > 0 ? _PadKey.right : _PadKey.left)
          : (delta.dy > 0 ? _PadKey.down : _PadKey.up),
    );
    _origin = event.localPosition;
  }

  void _onUp(PointerEvent event, {required bool tapped}) {
    if (event.pointer != _pointer) return;
    _endHold();
    final key = _pressed;
    if (tapped && key != null && !_swiping && !_repeated) _activate(key);
    setState(() {
      _pointer = null;
      _pressed = null;
      _swiping = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = math.min(constraints.maxWidth, 320.0);
        Widget key(
          _PadKey key,
          String label,
          Alignment alignment,
          Widget child,
        ) {
          final pressed = _pressed == key;
          final ok = key == _PadKey.ok;
          return Align(
            alignment: alignment,
            child: Semantics(
              button: true,
              label: label,
              onTap: () => _activate(key),
              child: Container(
                width: size * (ok ? 0.34 : 0.26),
                height: size * (ok ? 0.34 : 0.26),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: pressed
                      ? (ok ? ZoraColors.primary : ZoraColors.surfaceStrong)
                      : (ok
                            ? ZoraColors.surfaceRaised
                            : ZoraColors.transparent),
                  border: ok
                      ? Border.all(color: ZoraColors.borderStrong)
                      : null,
                ),
                child: IconTheme(
                  data: IconThemeData(
                    color: pressed && ok
                        ? ZoraColors.onPrimary
                        : (ok ? ZoraColors.text : ZoraColors.textSecondary),
                    size: 32,
                  ),
                  child: DefaultTextStyle(
                    style: ZoraType.title.copyWith(
                      color: pressed && ok
                          ? ZoraColors.onPrimary
                          : ZoraColors.text,
                    ),
                    child: ExcludeSemantics(child: child),
                  ),
                ),
              ),
            ),
          );
        }

        return Semantics(
          container: true,
          label: 'TV navigation pad',
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (event) => _onDown(event, size),
            onPointerMove: _onMove,
            onPointerUp: (event) => _onUp(event, tapped: true),
            onPointerCancel: (event) => _onUp(event, tapped: false),
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: ZoraColors.surface,
                border: Border.all(
                  color: _swiping
                      ? ZoraColors.borderStrong
                      : ZoraColors.borderSubtle,
                ),
              ),
              child: Stack(
                children: [
                  key(
                    _PadKey.up,
                    'Up',
                    const Alignment(0, -0.78),
                    const Icon(Icons.keyboard_arrow_up_rounded),
                  ),
                  key(
                    _PadKey.down,
                    'Down',
                    const Alignment(0, 0.78),
                    const Icon(Icons.keyboard_arrow_down_rounded),
                  ),
                  key(
                    _PadKey.left,
                    'Left',
                    const Alignment(-0.78, 0),
                    const Icon(Icons.keyboard_arrow_left_rounded),
                  ),
                  key(
                    _PadKey.right,
                    'Right',
                    const Alignment(0.78, 0),
                    const Icon(Icons.keyboard_arrow_right_rounded),
                  ),
                  key(_PadKey.ok, 'OK', Alignment.center, const Text('OK')),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
