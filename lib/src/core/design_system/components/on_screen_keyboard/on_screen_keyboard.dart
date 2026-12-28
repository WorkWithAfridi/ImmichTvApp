import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../tv/tv_focusable.dart';
import '../../../tv/tv_key_map.dart';
import '../../../tv/tv_text_input.dart';
import '../../foundations/zora_colors.dart';

/// What the keyboard is typing, which decides its layout.
enum OnScreenKeyboardType {
  /// Letters with a symbol layer: names, passwords, API keys.
  alphabetic,

  /// Letters plus a digit row and URL shortcuts (`https://`, `:2283`, `.com`,
  /// `/`): server addresses, including IP addresses.
  url,

  /// Letters plus `@` and domain shortcuts.
  email,

  /// A phone-style 3 × 4 digit pad: PINs.
  numeric,
}

/// The TV text keyboard. It types into a `readOnly` [TextField] that shares
/// its [controller] and [focusNode], so the system keyboard never covers the
/// screen.
///
/// Besides its own keys it accepts, while it or its field has focus:
///
/// * a hardware or Bluetooth keyboard, and the remote's number keys;
/// * a paired phone or BLE remote, through [TvTextInput].
///
/// All of them go through the same insert path, so [maxLength],
/// [onMaxLengthReached] and the numeric filter always apply.
///
/// D-pad: rows wrap around at their ends, and holding select on backspace
/// keeps deleting.
class OnScreenKeyboard extends StatefulWidget {
  const OnScreenKeyboard({
    super.key,
    required this.controller,
    this.focusNode,
    this.firstKeyFocusNode,
    this.type = OnScreenKeyboardType.alphabetic,
    this.onChanged,
    this.onDone,
    this.onKeyPressed,
    this.showDoneButton = true,
    this.doneLabel = 'Done',
    this.allowDecimal = true,
    this.showDecimalButton = true,
    this.allowNegative = false,
    this.maxLength,
    this.onMaxLengthReached,
    this.onUseSystemKeyboard,
    this.wrapRows = true,
    this.enabled = true,
    this.keepSystemKeyboardHidden = true,
    this.includeSafeAreaBottomPadding = true,
    this.padding = const EdgeInsets.fromLTRB(6, 6, 6, 8),
    this.keySpacing = 5,
    this.keyBorderRadius = 9,
  });

  final TextEditingController controller;

  /// The field this keyboard fills. Typing on a hardware keyboard or phone
  /// while it has focus goes to this keyboard.
  final FocusNode? focusNode;

  /// Focus node for the first key, so the field can send Down / OK here.
  final FocusNode? firstKeyFocusNode;
  final OnScreenKeyboardType type;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onDone;
  final ValueChanged<String>? onKeyPressed;
  final bool showDoneButton;
  final String doneLabel;
  final bool allowDecimal;
  final bool showDecimalButton;
  final bool allowNegative;
  final int? maxLength;
  final VoidCallback? onMaxLengthReached;

  /// Shows a key that hands entry to the platform keyboard (voice typing,
  /// the Google TV phone keyboard). Hidden when null.
  final VoidCallback? onUseSystemKeyboard;

  /// Left on a row's first key goes to its last key and back. Turn off when
  /// something sits beside the keyboard (search results), so Left / Right
  /// can leave it.
  final bool wrapRows;
  final bool enabled;
  final bool keepSystemKeyboardHidden;
  final bool includeSafeAreaBottomPadding;
  final EdgeInsets padding;
  final double keySpacing;
  final double keyBorderRadius;

  @override
  State<OnScreenKeyboard> createState() => _OnScreenKeyboardState();
}

enum _AlphabeticCase { lower, shifted, capsLock }

enum _SymbolPage { first, second }

class _OnScreenKeyboardState extends State<OnScreenKeyboard>
    implements TvTextInputTarget {
  _AlphabeticCase _alphabeticCase = _AlphabeticCase.lower;
  bool _showSymbols = false;
  _SymbolPage _symbolPage = _SymbolPage.first;
  final FocusNode _regionNode = FocusNode(
    debugLabel: 'onScreenKeyboard',
    skipTraversal: true,
    canRequestFocus: false,
  );

  /// Keys whose down event this keyboard consumed, so their up and repeat
  /// events are consumed too and never reach a focused key.
  final Set<PhysicalKeyboardKey> _swallowed = <PhysicalKeyboardKey>{};

  bool get _isNumeric => widget.type == OnScreenKeyboardType.numeric;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_handleControllerChanged);
    FocusManager.instance.addEarlyKeyEventHandler(_handleHardwareKey);
    TvTextInput.register(this, _owns);
    _hideSystemKeyboardIfNeeded();
  }

  @override
  void didUpdateWidget(covariant OnScreenKeyboard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_handleControllerChanged);
      widget.controller.addListener(_handleControllerChanged);
    }
    if (oldWidget.type != widget.type) {
      _showSymbols = false;
      _alphabeticCase = _AlphabeticCase.lower;
    }
    _hideSystemKeyboardIfNeeded();
  }

  @override
  void dispose() {
    TvTextInput.unregister(this);
    FocusManager.instance.removeEarlyKeyEventHandler(_handleHardwareKey);
    widget.controller.removeListener(_handleControllerChanged);
    _regionNode.dispose();
    super.dispose();
  }

  @override
  Object get field => widget.controller;

  @override
  bool get obscuresText =>
      _isNumeric ||
      (widget.focusNode?.context
              ?.findAncestorWidgetOfExactType<EditableText>()
              ?.obscureText ??
          false);

  @override
  bool get isNumeric => _isNumeric;

  bool _owns(FocusNode node) {
    if (!mounted || !widget.enabled) return false;
    if (node == widget.focusNode) return true;
    return node.ancestors.contains(_regionNode);
  }

  void _handleControllerChanged() {
    widget.onChanged?.call(widget.controller.text);
  }

  void _hideSystemKeyboardIfNeeded() {
    if (!widget.keepSystemKeyboardHidden) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
    });
  }

  // ---------------------------------------------------------------------------
  // Hardware keyboard and remote number keys.

  KeyEventResult _handleHardwareKey(KeyEvent event) {
    if (event is KeyUpEvent) {
      return _swallowed.remove(event.physicalKey)
          ? KeyEventResult.handled
          : KeyEventResult.ignored;
    }
    final focus = FocusManager.instance.primaryFocus;
    if (focus == null || !_owns(focus)) return KeyEventResult.ignored;
    if (event is KeyRepeatEvent && !_swallowed.contains(event.physicalKey)) {
      return KeyEventResult.ignored;
    }

    final key = event.logicalKey;
    final bool handled;
    if (key == LogicalKeyboardKey.backspace) {
      handled = true;
      _backspace();
    } else {
      final character = _typedCharacter(event);
      handled = character != null;
      if (character != null) _insertText(character);
    }
    if (!handled) return KeyEventResult.ignored;
    _swallowed.add(event.physicalKey);
    return KeyEventResult.handled;
  }

  /// The printable character [event] types, if this keyboard accepts it.
  /// Select, Enter and gamepad buttons stay with focus navigation.
  String? _typedCharacter(KeyEvent event) {
    final key = event.logicalKey;
    if (isTvSelectKey(key) && key != LogicalKeyboardKey.space) return null;
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed ||
        keyboard.isMetaPressed ||
        keyboard.isAltPressed) {
      return null;
    }
    final character = event.character;
    if (character == null || character.isEmpty) return null;
    final code = character.runes.first;
    if (code < 0x20 || code == 0x7f) return null;
    if (_isNumeric) {
      if (RegExp(r'^\d$').hasMatch(character)) return character;
      if (character == '.' && widget.allowDecimal) return character;
      if (character == '-' && widget.allowNegative) return character;
      return null;
    }
    return character;
  }

  // ---------------------------------------------------------------------------
  // TvTextInputTarget: a paired phone or BLE remote types through these.

  @override
  bool insertText(String text) {
    if (!widget.enabled || text.isEmpty) return false;
    final accepted = _isNumeric
        ? text.split('').where((c) => _typedCharacterFor(c) != null).join()
        : text;
    if (accepted.isEmpty) return false;
    final before = widget.controller.text;
    _insertText(accepted);
    return widget.controller.text != before;
  }

  String? _typedCharacterFor(String character) {
    if (RegExp(r'^\d$').hasMatch(character)) return character;
    if (character == '.' && widget.allowDecimal) return character;
    if (character == '-' && widget.allowNegative) return character;
    return null;
  }

  @override
  bool backspace() {
    if (!widget.enabled || widget.controller.text.isEmpty) return false;
    _backspace();
    return true;
  }

  @override
  bool clear() {
    if (!widget.enabled || widget.controller.text.isEmpty) return false;
    widget.controller.value = const TextEditingValue(
      selection: TextSelection.collapsed(offset: 0),
    );
    widget.onKeyPressed?.call('clear');
    return true;
  }

  @override
  bool submit() {
    if (!widget.enabled || widget.onDone == null) return false;
    _handleDone();
    return true;
  }

  // ---------------------------------------------------------------------------
  // Editing.

  void _insertText(String text) {
    if (!widget.enabled) return;

    _hideSystemKeyboardIfNeeded();
    final value = widget.controller.value;
    final currentText = value.text;
    final maxLength = widget.maxLength;
    final selection = value.selection;

    final int start;
    final int end;

    if (selection.isValid) {
      start = math.min(selection.start, selection.end);
      end = math.max(selection.start, selection.end);
    } else {
      start = currentText.length;
      end = currentText.length;
    }

    var newText = currentText.replaceRange(start, end, text);
    var newOffset = start + text.length;
    var reachedMaxLength = false;

    if (maxLength != null && newText.length > maxLength) {
      newText = newText.substring(0, maxLength);
      newOffset = math.min(newOffset, maxLength);
    }

    if (maxLength != null &&
        currentText.length < maxLength &&
        newText.length == maxLength) {
      reachedMaxLength = true;
    }

    widget.controller.value = value.copyWith(
      text: newText,
      selection: TextSelection.collapsed(offset: newOffset),
      composing: TextRange.empty,
    );

    widget.onKeyPressed?.call(text);

    if (reachedMaxLength) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          widget.onMaxLengthReached?.call();
        }
      });
    }

    if (!_isNumeric &&
        _alphabeticCase == _AlphabeticCase.shifted &&
        RegExp(r'^[A-Za-z]$').hasMatch(text)) {
      setState(() {
        _alphabeticCase = _AlphabeticCase.lower;
      });
    }
  }

  void _backspace() {
    if (!widget.enabled) return;

    _hideSystemKeyboardIfNeeded();
    final value = widget.controller.value;
    final currentText = value.text;
    final selection = value.selection;

    if (currentText.isEmpty) return;

    late final int start;
    late final int end;

    if (selection.isValid && !selection.isCollapsed) {
      start = math.min(selection.start, selection.end);
      end = math.max(selection.start, selection.end);
    } else if (selection.isValid && selection.start > 0) {
      start = selection.start - 1;
      end = selection.start;
    } else if (!selection.isValid) {
      start = currentText.length - 1;
      end = currentText.length;
    } else {
      return;
    }

    final newText = currentText.replaceRange(start, end, '');

    widget.controller.value = value.copyWith(
      text: newText,
      selection: TextSelection.collapsed(offset: start),
      composing: TextRange.empty,
    );

    widget.onKeyPressed?.call('backspace');
  }

  /// Shift cycles lower → one capital → caps lock → lower. A remote has no
  /// reliable double press, so caps lock is one more press away.
  void _handleShiftPressed() {
    if (!widget.enabled) return;
    setState(() {
      _alphabeticCase = switch (_alphabeticCase) {
        _AlphabeticCase.lower => _AlphabeticCase.shifted,
        _AlphabeticCase.shifted => _AlphabeticCase.capsLock,
        _AlphabeticCase.capsLock => _AlphabeticCase.lower,
      };
    });
  }

  void _toggleSymbolMode() {
    if (!widget.enabled) return;
    setState(() {
      _showSymbols = !_showSymbols;
      _symbolPage = _SymbolPage.first;
    });
  }

  void _toggleSymbolPage() {
    if (!widget.enabled) return;
    setState(() {
      _symbolPage = _symbolPage == _SymbolPage.first
          ? _SymbolPage.second
          : _SymbolPage.first;
    });
  }

  void _handleDone() {
    if (!widget.enabled) return;
    _hideSystemKeyboardIfNeeded();
    widget.onKeyPressed?.call('done');
    widget.onDone?.call();
  }

  String _displayLetter(String value) {
    switch (_alphabeticCase) {
      case _AlphabeticCase.lower:
        return value.toLowerCase();
      case _AlphabeticCase.shifted:
      case _AlphabeticCase.capsLock:
        return value.toUpperCase();
    }
  }

  // ---------------------------------------------------------------------------
  // Layout.

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = _resolvePalette(theme);
    final mediaQuery = MediaQuery.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final shortestSide = mediaQuery.size.shortestSide;
        final isTablet = shortestSide >= 600 || constraints.maxWidth >= 700;
        final spacing = widget.keySpacing;
        // Letter layouts with extra rows get slightly shorter keys so the
        // field and keyboard still fit one TV screen.
        final extraRows = switch (widget.type) {
          OnScreenKeyboardType.url => 2,
          OnScreenKeyboardType.email => 1,
          _ => 0,
        };
        final keyHeight = isTablet ? (extraRows > 0 ? 42.0 : 46.0) : 38.0;
        final iconSize = isTablet ? 20.0 : 18.0;
        final resolvedPadding = widget.includeSafeAreaBottomPadding
            ? widget.padding.add(
                EdgeInsets.only(
                  bottom: math.max(mediaQuery.padding.bottom, isTablet ? 4 : 8),
                ),
              )
            : widget.padding;
        final keyLabelStyle = theme.textTheme.titleMedium?.copyWith(
          color: palette.text,
          fontWeight: FontWeight.w500,
          fontSize: isTablet ? 17 : 15,
          letterSpacing: -0.1,
        );
        final specialLabelStyle = theme.textTheme.bodyMedium?.copyWith(
          color: palette.mutedText,
          fontWeight: FontWeight.w600,
          fontSize: isTablet ? 13 : 12,
        );
        final style = _KeyStyle(
          keyHeight: keyHeight,
          spacing: spacing,
          iconSize: iconSize,
          palette: palette,
          keyLabelStyle: keyLabelStyle,
          specialLabelStyle: specialLabelStyle,
        );

        return Focus(
          focusNode: _regionNode,
          child: Container(
            color: palette.background,
            padding: resolvedPadding,
            child: FocusTraversalGroup(
              policy: ReadingOrderTraversalPolicy(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: _withSpacing(
                  _isNumeric ? _numericRows(style) : _letterRows(style),
                  spacing,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  List<Widget> _withSpacing(List<Widget> rows, double spacing) => [
    for (var i = 0; i < rows.length; i++) ...[
      if (i > 0) SizedBox(height: spacing),
      rows[i],
    ],
  ];

  _ResolvedKeyboardPalette _resolvePalette(ThemeData theme) {
    final primary = theme.colorScheme.primary;
    final onPrimary = theme.colorScheme.onPrimary;

    return _ResolvedKeyboardPalette(
      // Sits on whatever surface hosts it: a dialog, a page, a panel.
      background: ZoraColors.transparent,
      key: ZoraColors.surface,
      specialKey: ZoraColors.surfaceSubtle,
      activeKey: primary,
      text: ZoraColors.text,
      mutedText: ZoraColors.textSecondary,
      activeText: onPrimary,
    );
  }

  _KeyboardKeySpec _char(String key) {
    final label = _showSymbols ? key : _displayLetter(key);
    return _KeyboardKeySpec.character(label: label, value: label);
  }

  List<Widget> _letterRows(_KeyStyle style) {
    final rows = _showSymbols
        ? (_symbolPage == _SymbolPage.first
              ? <List<String>>[
                  <String>['1', '2', '3', '4', '5', '6', '7', '8', '9', '0'],
                  <String>['@', '#', '\$', '&', '*', '(', ')', '\'', '"'],
                  <String>['-', '+', '/', ':', ';', '!', '?'],
                ]
              : <List<String>>[
                  <String>['[', ']', '{', '}', '%', '^', '=', '_', '\\', '|'],
                  <String>['~', '<', '>', '€', '£', '¥', '•', '.', ','],
                  <String>['`', '…', '§', '°', '÷', '×'],
                ])
        : <List<String>>[
            <String>['q', 'w', 'e', 'r', 't', 'y', 'u', 'i', 'o', 'p'],
            <String>['a', 's', 'd', 'f', 'g', 'h', 'j', 'k', 'l'],
            <String>['z', 'x', 'c', 'v', 'b', 'n', 'm'],
          ];

    // Typing a server address or an email on a remote is mostly digits and a
    // few separators; keep them one press away instead of behind ?123.
    final shortcuts = switch (widget.type) {
      OnScreenKeyboardType.url => const <String>[
        'https://',
        'http://',
        ':2283',
        '.com',
        '/',
      ],
      OnScreenKeyboardType.email => const <String>[
        '@',
        '.com',
        '_',
        '-',
        '.net',
      ],
      _ => const <String>[],
    };
    final showDigitRow =
        widget.type == OnScreenKeyboardType.url && !_showSymbols;
    // The second-to-last key of the bottom row follows the field type.
    final secondaryPunctuation = switch (widget.type) {
      OnScreenKeyboardType.url => '/',
      OnScreenKeyboardType.email => '@',
      _ => ',',
    };

    final keyRows = <List<_KeyboardKeySpec>>[
      if (shortcuts.isNotEmpty)
        [
          for (final value in shortcuts)
            _KeyboardKeySpec.character(
              label: value,
              value: value,
              flex: value.length > 3 ? 14 : 10,
              isShortcut: true,
            ),
        ],
      if (showDigitRow)
        [
          for (final digit in '1234567890'.split(''))
            _KeyboardKeySpec.character(label: digit, value: digit),
        ],
      rows[0].map(_char).toList(),
      rows[1].map(_char).toList(),
      [
        _showSymbols
            ? _KeyboardKeySpec.action(
                label: _symbolPage == _SymbolPage.first ? '#+=' : '123',
                semanticLabel: 'More symbols',
                onTap: _toggleSymbolPage,
                flex: 18,
              )
            : _KeyboardKeySpec.iconAction(
                icon: _alphabeticCase == _AlphabeticCase.capsLock
                    ? Icons.keyboard_capslock_rounded
                    : Icons.arrow_upward_rounded,
                semanticLabel: switch (_alphabeticCase) {
                  _AlphabeticCase.lower => 'Shift',
                  _AlphabeticCase.shifted => 'Shift on, press for caps lock',
                  _AlphabeticCase.capsLock => 'Caps lock on',
                },
                onTap: _handleShiftPressed,
                flex: 18,
                isActive: _alphabeticCase != _AlphabeticCase.lower,
              ),
        ...rows[2].map(_char),
        _KeyboardKeySpec.iconAction(
          icon: Icons.backspace_outlined,
          semanticLabel: 'Delete',
          onTap: _backspace,
          flex: 18,
          repeats: true,
        ),
      ],
      [
        _KeyboardKeySpec.action(
          label: _showSymbols ? 'ABC' : '?123',
          semanticLabel: _showSymbols ? 'Letters' : 'Numbers and symbols',
          onTap: _toggleSymbolMode,
          flex: 17,
        ),
        if (widget.onUseSystemKeyboard != null)
          _KeyboardKeySpec.iconAction(
            icon: Icons.keyboard_alt_outlined,
            semanticLabel: 'Use system keyboard',
            onTap: widget.onUseSystemKeyboard!,
            flex: 12,
          ),
        _KeyboardKeySpec.character(
          label: secondaryPunctuation,
          value: secondaryPunctuation,
          flex: 10,
        ),
        _KeyboardKeySpec.action(
          label: 'Space',
          onTap: () => _insertText(' '),
          flex: widget.onUseSystemKeyboard != null ? 36 : 48,
        ),
        _KeyboardKeySpec.character(label: '.', value: '.', flex: 10),
        if (widget.showDoneButton)
          _KeyboardKeySpec.action(
            label: widget.doneLabel,
            onTap: _handleDone,
            flex: 21,
            isPrimary: true,
          ),
      ],
    ];

    return [
      for (var i = 0; i < keyRows.length; i++)
        _buildKeyRow(
          keys: keyRows[i],
          style: style,
          entryFocusNode: i == 0 ? widget.firstKeyFocusNode : null,
          // The nine-key middle row is inset like a physical keyboard.
          horizontalInset: keyRows[i].length == 9 ? 12 : 0,
        ),
    ];
  }

  List<Widget> _numericRows(_KeyStyle style) {
    final shouldShowDecimalButton =
        widget.allowDecimal && widget.showDecimalButton;

    final keyRows = <List<_KeyboardKeySpec>>[
      for (final row in const ['123', '456', '789'])
        [
          for (final digit in row.split(''))
            _KeyboardKeySpec.character(label: digit, value: digit),
        ],
      [
        if (widget.allowNegative)
          const _KeyboardKeySpec.character(label: '-', value: '-')
        else if (shouldShowDecimalButton)
          const _KeyboardKeySpec.character(label: '.', value: '.')
        else
          const _KeyboardKeySpec.disabled(),
        const _KeyboardKeySpec.character(label: '0', value: '0'),
        _KeyboardKeySpec.iconAction(
          icon: Icons.backspace_outlined,
          semanticLabel: 'Delete',
          onTap: _backspace,
          repeats: true,
        ),
      ],
      if (widget.showDoneButton)
        [
          _KeyboardKeySpec.action(
            label: widget.doneLabel,
            onTap: _handleDone,
            flex: 1,
          ),
        ],
    ];

    return [
      for (var i = 0; i < keyRows.length; i++)
        _buildKeyRow(
          keys: keyRows[i],
          style: style,
          entryFocusNode: i == 0 ? widget.firstKeyFocusNode : null,
        ),
    ];
  }

  Widget _buildKeyRow({
    required List<_KeyboardKeySpec> keys,
    required _KeyStyle style,
    FocusNode? entryFocusNode,
    double horizontalInset = 0,
  }) {
    return _WrappingRow(
      enabled: widget.wrapRows,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: horizontalInset),
        child: Row(
          children: [
            for (var index = 0; index < keys.length; index++) ...[
              Expanded(
                flex: keys[index].flex,
                child: _KeyboardKeyButton(
                  spec: keys[index],
                  style: style,
                  focusNode: index == 0 ? entryFocusNode : null,
                  borderRadius: widget.keyBorderRadius,
                  enabled: widget.enabled,
                  onCharacterTap: _insertText,
                ),
              ),
              if (index < keys.length - 1) SizedBox(width: style.spacing),
            ],
          ],
        ),
      ),
    );
  }
}

/// Left on a row's first key goes to its last key and Right on the last key
/// goes to the first, as on the platform TV keyboards.
class _WrappingRow extends StatelessWidget {
  const _WrappingRow({required this.enabled, required this.child});

  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: (node, event) {
        if (!enabled || event is KeyUpEvent) return KeyEventResult.ignored;
        final key = event.logicalKey;
        if (key != LogicalKeyboardKey.arrowLeft &&
            key != LogicalKeyboardKey.arrowRight) {
          return KeyEventResult.ignored;
        }
        final keys =
            node.traversalDescendants
                .where((n) => n.context != null && n.canRequestFocus)
                .toList()
              ..sort((a, b) => a.rect.left.compareTo(b.rect.left));
        if (keys.length < 2) return KeyEventResult.ignored;
        final focused = FocusManager.instance.primaryFocus;
        if (key == LogicalKeyboardKey.arrowLeft && focused == keys.first) {
          keys.last.requestFocus();
          return KeyEventResult.handled;
        }
        if (key == LogicalKeyboardKey.arrowRight && focused == keys.last) {
          keys.first.requestFocus();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: child,
    );
  }
}

class _KeyStyle {
  const _KeyStyle({
    required this.keyHeight,
    required this.spacing,
    required this.iconSize,
    required this.palette,
    required this.keyLabelStyle,
    required this.specialLabelStyle,
  });

  final double keyHeight;
  final double spacing;
  final double iconSize;
  final _ResolvedKeyboardPalette palette;
  final TextStyle? keyLabelStyle;
  final TextStyle? specialLabelStyle;
}

class _KeyboardKeyButton extends StatelessWidget {
  const _KeyboardKeyButton({
    required this.spec,
    required this.style,
    this.focusNode,
    required this.borderRadius,
    required this.enabled,
    required this.onCharacterTap,
  });

  final _KeyboardKeySpec spec;
  final _KeyStyle style;
  final FocusNode? focusNode;
  final double borderRadius;
  final bool enabled;
  final ValueChanged<String> onCharacterTap;

  @override
  Widget build(BuildContext context) {
    if (spec.kind == _KeyboardKeyKind.disabled) {
      return SizedBox(height: style.keyHeight);
    }

    final palette = style.palette;
    final isSpecial =
        spec.kind != _KeyboardKeyKind.character || spec.isShortcut;
    final backgroundColor = spec.isActive
        ? palette.activeKey
        : (isSpecial && !spec.isPrimary ? palette.specialKey : palette.key);
    final foregroundColor = spec.isActive
        ? palette.activeText
        : (isSpecial && !spec.isPrimary ? palette.mutedText : palette.text);

    final VoidCallback? onTap = switch (spec.kind) {
      _KeyboardKeyKind.character =>
        enabled ? () => onCharacterTap(spec.value!) : null,
      _KeyboardKeyKind.action ||
      _KeyboardKeyKind.iconAction => enabled ? spec.onTap : null,
      _KeyboardKeyKind.disabled => null,
    };

    final labelStyle =
        (isSpecial && !spec.isPrimary
                ? style.specialLabelStyle
                : style.keyLabelStyle)
            ?.copyWith(color: foregroundColor);

    return SizedBox(
      height: style.keyHeight,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 140),
        opacity: enabled ? 1 : 0.45,
        child: _RepeatableKeySurface(
          borderRadius: borderRadius,
          backgroundColor: backgroundColor,
          foregroundColor: foregroundColor,
          onTap: onTap,
          focusNode: focusNode,
          enabled: enabled,
          enableRepeat: spec.repeats && enabled,
          semanticLabel: spec.semanticLabel,
          child: Center(
            child: spec.icon != null
                ? Icon(spec.icon, size: style.iconSize, color: foregroundColor)
                : FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(spec.label, maxLines: 1, style: labelStyle),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _RepeatableKeySurface extends StatefulWidget {
  const _RepeatableKeySurface({
    required this.child,
    required this.borderRadius,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.onTap,
    this.focusNode,
    required this.enabled,
    required this.enableRepeat,
    this.semanticLabel,
  });

  final Widget child;
  final double borderRadius;
  final Color backgroundColor;
  final Color foregroundColor;
  final VoidCallback? onTap;
  final FocusNode? focusNode;
  final bool enabled;
  final bool enableRepeat;
  final String? semanticLabel;

  @override
  State<_RepeatableKeySurface> createState() => _RepeatableKeySurfaceState();
}

class _RepeatableKeySurfaceState extends State<_RepeatableKeySurface> {
  Timer? _repeatDelayTimer;
  Timer? _repeatTimer;

  @override
  void dispose() {
    _stopRepeating();
    super.dispose();
  }

  void _startRepeating() {
    if (!widget.enableRepeat || widget.onTap == null) return;
    _stopRepeating();
    _repeatDelayTimer = Timer(const Duration(milliseconds: 350), () {
      widget.onTap?.call();
      _repeatTimer = Timer.periodic(const Duration(milliseconds: 70), (_) {
        widget.onTap?.call();
      });
    });
  }

  void _stopRepeating() {
    _repeatDelayTimer?.cancel();
    _repeatTimer?.cancel();
    _repeatDelayTimer = null;
    _repeatTimer = null;
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onLongPressStart: widget.enableRepeat ? (_) => _startRepeating() : null,
      onLongPressEnd: widget.enableRepeat ? (_) => _stopRepeating() : null,
      onLongPressCancel: widget.enableRepeat ? _stopRepeating : null,
      child: TvFocusable(
        focusNode: widget.focusNode,
        enabled: widget.enabled,
        onPressed: widget.onTap,
        // Holding select on the remote repeats, like holding a touch.
        onRepeat: widget.enableRepeat ? widget.onTap : null,
        semanticLabel: widget.semanticLabel,
        builder: (context, focusState) {
          final isFocused = focusState.isFocused;
          // ZORA control focus: the key inverts to a white fill and its label
          // or icon is tinted to the dark ink.
          return AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              color: isFocused ? ZoraColors.primary : widget.backgroundColor,
              borderRadius: BorderRadius.circular(widget.borderRadius),
            ),
            child: Material(
              color: ZoraColors.transparent,
              borderRadius: BorderRadius.circular(widget.borderRadius),
              child: InkWell(
                onTap: widget.onTap,
                canRequestFocus: false,
                borderRadius: BorderRadius.circular(widget.borderRadius),
                splashColor: widget.foregroundColor.withValues(alpha: 0.08),
                highlightColor: widget.foregroundColor.withValues(alpha: 0.06),
                child: Center(
                  child: isFocused
                      ? ColorFiltered(
                          colorFilter: const ColorFilter.mode(
                            ZoraColors.onPrimary,
                            BlendMode.srcIn,
                          ),
                          child: widget.child,
                        )
                      : widget.child,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ResolvedKeyboardPalette {
  const _ResolvedKeyboardPalette({
    required this.background,
    required this.key,
    required this.specialKey,
    required this.activeKey,
    required this.text,
    required this.mutedText,
    required this.activeText,
  });

  final Color background;
  final Color key;
  final Color specialKey;
  final Color activeKey;
  final Color text;
  final Color mutedText;
  final Color activeText;
}

enum _KeyboardKeyKind { character, action, iconAction, disabled }

class _KeyboardKeySpec {
  const _KeyboardKeySpec._({
    required this.kind,
    required this.label,
    this.value,
    this.onTap,
    this.icon,
    this.flex = 10,
    this.isActive = false,
    this.isPrimary = false,
    this.isShortcut = false,
    this.repeats = false,
    this.semanticLabel,
  });

  final _KeyboardKeyKind kind;
  final String label;
  final String? value;
  final VoidCallback? onTap;
  final IconData? icon;
  final int flex;
  final bool isActive;

  /// The Done key: drawn like a letter key so it reads as the main action.
  final bool isPrimary;

  /// A multi-character shortcut such as `.com`.
  final bool isShortcut;

  /// Holding select or a touch repeats the key (backspace).
  final bool repeats;
  final String? semanticLabel;

  const _KeyboardKeySpec.character({
    required String label,
    required String value,
    int flex = 10,
    bool isShortcut = false,
  }) : this._(
         kind: _KeyboardKeyKind.character,
         label: label,
         value: value,
         flex: flex,
         isShortcut: isShortcut,
       );

  const _KeyboardKeySpec.action({
    required String label,
    required VoidCallback onTap,
    int flex = 10,
    bool isPrimary = false,
    String? semanticLabel,
  }) : this._(
         kind: _KeyboardKeyKind.action,
         label: label,
         onTap: onTap,
         flex: flex,
         isPrimary: isPrimary,
         semanticLabel: semanticLabel,
       );

  const _KeyboardKeySpec.iconAction({
    required IconData icon,
    required VoidCallback onTap,
    required String semanticLabel,
    int flex = 10,
    bool isActive = false,
    bool repeats = false,
  }) : this._(
         kind: _KeyboardKeyKind.iconAction,
         label: '',
         icon: icon,
         onTap: onTap,
         flex: flex,
         isActive: isActive,
         repeats: repeats,
         semanticLabel: semanticLabel,
       );

  const _KeyboardKeySpec.disabled({int flex = 10})
    : this._(kind: _KeyboardKeyKind.disabled, label: '', flex: flex);
}
