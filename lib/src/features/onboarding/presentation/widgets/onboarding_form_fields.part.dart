part of 'onboarding_form.dart';

/// The other ways to enter details: a phone, or the platform keyboard
/// (voice typing, the Google TV phone keyboard, a USB keyboard's IME).
///
/// Left and Right stay on this row at its ends. Without that, Right from the
/// last button found the nearest control in that direction, which was a key
/// of the keyboard below.
class _InputAlternatives extends StatefulWidget {
  const _InputAlternatives({
    required this.phoneFocusNode,
    required this.enabled,
    required this.usesScreenKeyboard,
    required this.onPhoneSetup,
    required this.onToggleInputMethod,
  });

  final FocusNode phoneFocusNode;
  final bool enabled;
  final bool usesScreenKeyboard;
  final VoidCallback onPhoneSetup;
  final VoidCallback onToggleInputMethod;

  @override
  State<_InputAlternatives> createState() => _InputAlternativesState();
}

class _InputAlternativesState extends State<_InputAlternatives> {
  final _toggleNode = FocusNode(debugLabel: 'inputMethodToggle');

  @override
  void dispose() {
    _toggleNode.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final key = event.logicalKey;
    final atEnd =
        (key == LogicalKeyboardKey.arrowRight && _toggleNode.hasPrimaryFocus) ||
        (key == LogicalKeyboardKey.arrowLeft &&
            widget.phoneFocusNode.hasPrimaryFocus);
    return atEnd ? KeyEventResult.handled : KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: _onKey,
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: Space.s8,
        runSpacing: Space.s8,
        children: [
          ZoraButton(
            focusNode: widget.phoneFocusNode,
            variant: ZoraButtonVariant.quiet,
            icon: Icons.qr_code_2_rounded,
            label: 'Type on your phone',
            onPressed: widget.enabled ? widget.onPhoneSetup : null,
          ),
          ZoraButton(
            focusNode: _toggleNode,
            variant: ZoraButtonVariant.quiet,
            icon: widget.usesScreenKeyboard
                ? Icons.keyboard_alt_outlined
                : Icons.keyboard_rounded,
            label: widget.usesScreenKeyboard
                ? 'Use system keyboard'
                : 'Use screen keyboard',
            onPressed: widget.enabled ? widget.onToggleInputMethod : null,
          ),
        ],
      ),
    );
  }
}

/// A sign-in field that works with a remote in both input modes.
///
/// * Screen keyboard ([readOnly]): Down or OK moves to the keyboard below,
///   Enter on a hardware keyboard submits, and typed characters are inserted
///   by the keyboard itself (`OnScreenKeyboard` owns this field's focus).
/// * System keyboard: the field is editable, Left / Right move the caret, and
///   Up / Down leave the field so the remote is never trapped in it.
class _OnboardingTextField extends StatelessWidget {
  const _OnboardingTextField({
    required this.controller,
    required this.focusNode,
    required this.enabled,
    required this.textInputAction,
    required this.decoration,
    this.keyboardType,
    this.autocorrect = true,
    this.enableSuggestions = true,
    this.style,
    this.onSubmitted,
    this.obscureText = false,
    this.readOnly = false,
    this.keyboardFocusNode,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool enabled;
  final TextInputAction textInputAction;
  final TextInputType? keyboardType;
  final bool autocorrect;
  final bool enableSuggestions;
  final InputDecoration decoration;
  final TextStyle? style;
  final ValueChanged<String>? onSubmitted;
  final bool obscureText;
  final bool readOnly;
  final FocusNode? keyboardFocusNode;

  @override
  Widget build(BuildContext context) {
    return TvTextFieldKeys(
      focusNode: focusNode,
      readOnly: readOnly,
      keyboardFocusNode: keyboardFocusNode,
      onSubmitted: onSubmitted == null
          ? null
          : () => onSubmitted!(controller.text),
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        enabled: enabled,
        readOnly: readOnly,
        showCursor: true,
        obscureText: obscureText,
        textInputAction: textInputAction,
        keyboardType: keyboardType,
        autocorrect: autocorrect,
        enableSuggestions: enableSuggestions,
        style: style,
        onSubmitted: onSubmitted,
        decoration: decoration,
      ),
    );
  }
}

class _TvPinStep extends StatelessWidget {
  const _TvPinStep({
    required this.title,
    required this.caption,
    required this.titleStyle,
    required this.captionStyle,
    required this.controller,
    required this.focusNode,
    required this.keyboardFocusNode,
    required this.fieldTextStyle,
    required this.enabled,
  });

  final String title;
  final String caption;
  final TextStyle? titleStyle;
  final TextStyle? captionStyle;
  final TextEditingController controller;
  final FocusNode focusNode;
  final FocusNode keyboardFocusNode;
  final TextStyle? fieldTextStyle;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(title, style: titleStyle, textAlign: TextAlign.center),
        const SizedBox(height: 12),
        Text(caption, style: captionStyle, textAlign: TextAlign.center),
        const SizedBox(height: 18),
        Focus(
          onKeyEvent: (_, event) {
            if (event is KeyDownEvent &&
                (event.logicalKey == LogicalKeyboardKey.arrowDown ||
                    event.logicalKey == LogicalKeyboardKey.enter ||
                    event.logicalKey == LogicalKeyboardKey.select ||
                    event.logicalKey == LogicalKeyboardKey.space)) {
              keyboardFocusNode.requestFocus();
              return KeyEventResult.handled;
            }
            return KeyEventResult.ignored;
          },
          child: TextField(
            controller: controller,
            focusNode: focusNode,
            enabled: enabled,
            readOnly: true,
            showCursor: true,
            textAlign: TextAlign.center,
            obscureText: true,
            obscuringCharacter: '*',
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(4),
            ],
            style: fieldTextStyle?.copyWith(
              fontWeight: FontWeight.w700,
              letterSpacing: 6,
            ),
            decoration: const InputDecoration(
              labelText: 'PIN',
              hintText: '0000',
              counterText: '',
            ),
          ),
        ),
      ],
    );
  }
}

class _AuthMethodSelector extends StatelessWidget {
  const _AuthMethodSelector({
    required this.selectedMethod,
    required this.passwordFocusNode,
    required this.apiKeyFocusNode,
    required this.ssoFocusNode,
    required this.ssoLabel,
    required this.enabled,
    required this.onSelected,
    required this.onSsoSelected,
  });

  final ImmichAuthMethod selectedMethod;
  final FocusNode passwordFocusNode;
  final FocusNode apiKeyFocusNode;
  final FocusNode ssoFocusNode;

  /// Shown as a third option when the server offers single sign-on.
  final String? ssoLabel;
  final bool enabled;
  final ValueChanged<ImmichAuthMethod> onSelected;
  final VoidCallback? onSsoSelected;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _AuthMethodOption(
          label: 'Email / Password',
          subtitle: 'Immich account sign-in',
          isSelected: selectedMethod == ImmichAuthMethod.password,
          focusNode: passwordFocusNode,
          enabled: enabled,
          onPressed: () => onSelected(ImmichAuthMethod.password),
        ),
        const SizedBox(height: Space.s12),
        _AuthMethodOption(
          label: 'API Key',
          subtitle: 'Personal access key',
          isSelected: selectedMethod == ImmichAuthMethod.apiKey,
          focusNode: apiKeyFocusNode,
          enabled: enabled,
          onPressed: () => onSelected(ImmichAuthMethod.apiKey),
        ),
        if (ssoLabel case final label?) ...[
          const SizedBox(height: Space.s12),
          _AuthMethodOption(
            label: label,
            subtitle: "Your server's sign-in page",
            isSelected: false,
            focusNode: ssoFocusNode,
            enabled: enabled,
            onPressed: () => onSsoSelected?.call(),
          ),
        ],
      ],
    );
  }
}

class _AuthMethodOption extends StatelessWidget {
  const _AuthMethodOption({
    required this.label,
    required this.subtitle,
    required this.isSelected,
    required this.focusNode,
    required this.enabled,
    required this.onPressed,
  });

  final String label;
  final String subtitle;
  final bool isSelected;
  final FocusNode focusNode;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Align(
      alignment: Alignment.center,
      child: FractionallySizedBox(
        widthFactor: 0.64,
        child: TvFocusable(
          focusNode: focusNode,
          enabled: enabled,
          onPressed: onPressed,
          builder: (_, focusState) {
            final isHighlighted = focusState.isActive || isSelected;

            return AnimatedContainer(
              duration: ZoraMotion.state,
              padding: EdgeInsets.symmetric(horizontal: 14.0, vertical: 12.0),
              decoration: BoxDecoration(
                color: isHighlighted
                    ? ZoraColors.surfaceSubtle
                    : ZoraColors.surfaceRaised,
                borderRadius: BorderRadius.circular(Radii.control),
                border: focusState.isActive
                    ? Border.all(
                        color: ZoraColors.focus,
                        width: focusState.isFocused ? 3.2 : 2.4,
                      )
                    : null,
                boxShadow: focusState.isFocused
                    ? const [
                        BoxShadow(
                          color: ZoraColors.focusHalo,
                          blurRadius: 24,
                          spreadRadius: 2,
                        ),
                      ]
                    : null,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: ZoraColors.text,
                    ),
                  ),
                  const SizedBox(height: Space.s8),
                  Text(
                    subtitle,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: ZoraColors.textSecondary,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ScaledFieldWidth extends StatelessWidget {
  const _ScaledFieldWidth({required this.widthFactor, required this.child});

  final double widthFactor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.center,
      child: FractionallySizedBox(widthFactor: widthFactor, child: child),
    );
  }
}
