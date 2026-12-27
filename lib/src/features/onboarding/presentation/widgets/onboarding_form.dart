import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/domain/entities/immich_auth_method.dart';
import '../../../../core/design_system/components/zora_buttons.dart';
import '../../../../core/tv/tv_focusable.dart';
import '../../../../core/tv/tv_key_map.dart';
import '../../../../core/design_system/components/on_screen_keyboard/on_screen_keyboard.dart';
import 'onboarding_input_method.dart';
import '../view_models/onboarding_state.dart';
import 'onboarding_status_banner.dart';
import '../../../../core/design_system/foundations/zora_colors.dart';
import '../../../../core/design_system/foundations/zora_typography.dart';
import '../../../../core/design_system/foundations/zora_layout.dart';

enum OnboardingKeyboardField {
  server,
  email,
  password,
  apiKey,
  pin,
  confirmPin,
}

class OnboardingForm extends StatelessWidget {
  const OnboardingForm({
    super.key,
    required this.theme,
    required this.state,
    required this.isTvLayout,
    required this.useMockServices,
    required this.serverController,
    required this.emailController,
    required this.passwordController,
    required this.apiKeyController,
    required this.pinController,
    required this.confirmPinController,
    required this.pinDigitControllers,
    required this.confirmPinDigitControllers,
    required this.pinDigitFocusNodes,
    required this.confirmPinDigitFocusNodes,
    required this.serverFieldFocusNode,
    required this.passwordAuthMethodFocusNode,
    required this.apiKeyAuthMethodFocusNode,
    required this.emailFieldFocusNode,
    required this.passwordFieldFocusNode,
    required this.apiKeyFieldFocusNode,
    required this.apiKeyPasteFocusNode,
    required this.pinFieldFocusNode,
    required this.confirmPinFieldFocusNode,
    required this.serverKeyboardFocusNode,
    required this.emailKeyboardFocusNode,
    required this.passwordKeyboardFocusNode,
    required this.apiKeyKeyboardFocusNode,
    required this.pinKeyboardFocusNode,
    required this.confirmPinKeyboardFocusNode,
    required this.phoneSetupFocusNode,
    required this.passwordRevealFocusNode,
    required this.isConfirmingPin,
    required this.activeKeyboardField,
    required this.inputMethod,
    required this.onAuthMethodChanged,
    required this.onEmailNext,
    required this.onPrimaryAction,
    required this.onSkipPin,
    required this.onPhoneSetup,
    required this.onToggleInputMethod,
    required this.obscurePassword,
    required this.onTogglePasswordVisibility,
  });

  final ThemeData theme;
  final OnboardingState state;
  final bool isTvLayout;
  final bool useMockServices;
  final TextEditingController serverController;
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final TextEditingController apiKeyController;
  final TextEditingController pinController;
  final TextEditingController confirmPinController;
  final List<TextEditingController> pinDigitControllers;
  final List<TextEditingController> confirmPinDigitControllers;
  final List<FocusNode> pinDigitFocusNodes;
  final List<FocusNode> confirmPinDigitFocusNodes;
  final FocusNode serverFieldFocusNode;
  final FocusNode passwordAuthMethodFocusNode;
  final FocusNode apiKeyAuthMethodFocusNode;
  final FocusNode emailFieldFocusNode;
  final FocusNode passwordFieldFocusNode;
  final FocusNode apiKeyFieldFocusNode;
  final FocusNode apiKeyPasteFocusNode;
  final FocusNode pinFieldFocusNode;
  final FocusNode confirmPinFieldFocusNode;
  final FocusNode serverKeyboardFocusNode;
  final FocusNode emailKeyboardFocusNode;
  final FocusNode passwordKeyboardFocusNode;
  final FocusNode apiKeyKeyboardFocusNode;
  final FocusNode pinKeyboardFocusNode;
  final FocusNode confirmPinKeyboardFocusNode;
  final FocusNode phoneSetupFocusNode;
  final FocusNode passwordRevealFocusNode;
  final bool isConfirmingPin;
  final OnboardingKeyboardField? activeKeyboardField;
  final OnboardingInputMethod inputMethod;
  final ValueChanged<ImmichAuthMethod> onAuthMethodChanged;
  final VoidCallback onEmailNext;
  final VoidCallback onPrimaryAction;
  final VoidCallback onSkipPin;

  /// Opens phone setup: scan a code and type the details on the phone.
  final VoidCallback onPhoneSetup;

  /// Switches between the on-screen keyboard and the system keyboard.
  final VoidCallback onToggleInputMethod;
  final bool obscurePassword;
  final VoidCallback onTogglePasswordVisibility;

  /// Title and one-line guidance for the current step; the PIN step draws
  /// its own.
  (String, String)? get _stepHeading => switch (state.step) {
    OnboardingStep.server => (
      'Connect to Immich',
      'Enter the address of your Immich server.',
    ),
    OnboardingStep.authMethod => ('Sign in', 'Pick how this profile signs in.'),
    OnboardingStep.credentials => switch (state.authMethod) {
      ImmichAuthMethod.password => (
        'Sign in',
        'Enter your Immich email and password.',
      ),
      ImmichAuthMethod.apiKey => (
        'Use an API key',
        'Create a key in Immich under Account settings.',
      ),
    },
    OnboardingStep.pin => null,
  };

  @override
  Widget build(BuildContext context) {
    final typographyScale = 0.9;
    final usesAccessoryInput = inputMethod == OnboardingInputMethod.tvKeyboard;
    final isSubmitting = state.isBusy;
    final isServerStep = state.step == OnboardingStep.server;
    final isAuthMethodStep = state.step == OnboardingStep.authMethod;
    final isCredentialsStep = state.step == OnboardingStep.credentials;
    final isPasswordMode = state.authMethod == ImmichAuthMethod.password;

    final fieldTextStyle =
        (isTvLayout ? theme.textTheme.titleMedium : theme.textTheme.bodyLarge)
            ?.copyWith(fontSize: 16.2);
    final pinPromptStyle =
        (isTvLayout ? theme.textTheme.titleLarge : theme.textTheme.titleMedium)
            ?.copyWith(fontWeight: FontWeight.w700, fontSize: 19.8);
    final pinCaptionStyle = theme.textTheme.bodyMedium?.copyWith(
      color: ZoraColors.textSecondary,
      fontSize: 13.5,
      height: 1.45,
    );
    final fieldSpacing = 11.8;
    final statusPadding = 14.0;
    const fieldWidthFactor = 1.0;

    return Theme(
      data: theme.copyWith(
        inputDecorationTheme: theme.inputDecorationTheme.copyWith(
          contentPadding: EdgeInsets.symmetric(
            horizontal: 16.0,
            vertical: 14.0,
          ),
          labelStyle:
              (isTvLayout
                      ? theme.textTheme.titleSmall
                      : theme.textTheme.bodyLarge)
                  ?.copyWith(fontSize: 14.4),
          hintStyle:
              (isTvLayout
                      ? theme.textTheme.titleSmall
                      : theme.textTheme.bodyLarge)
                  ?.copyWith(color: ZoraColors.textMuted, fontSize: 14.4),
        ),
      ),
      child: DefaultTextStyle.merge(
        style: (theme.textTheme.bodyLarge ?? const TextStyle()).copyWith(
          fontSize: 14.4,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (_stepHeading case (final title, final message)) ...[
              Text(title, style: ZoraType.h1, textAlign: TextAlign.center),
              const SizedBox(height: Space.s8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: ZoraType.bodyLarge.copyWith(
                  color: ZoraColors.textSecondary,
                ),
              ),
              const SizedBox(height: Space.s24),
            ],
            if (useMockServices) ...[
              OnboardingStatusBanner(
                icon: Icons.auto_awesome_outlined,
                color: ZoraColors.text,
                message:
                    'Demo mode is on. Authentication, library browsing, pagination, and fullscreen viewing are currently backed by mock data so we can polish the UI before real API rollout.',
                padding: statusPadding,
                isTvLayout: isTvLayout,
                typographyScale: typographyScale,
              ),
              SizedBox(height: fieldSpacing),
            ],
            if (state.errorMessage case final message?) ...[
              OnboardingStatusBanner(
                icon: Icons.error_outline,
                color: ZoraColors.negativeText,
                message: message,
                padding: statusPadding,
                isTvLayout: isTvLayout,
                typographyScale: typographyScale,
              ),
              SizedBox(height: fieldSpacing),
            ],
            if (isServerStep || isCredentialsStep) ...[
              _InputAlternatives(
                phoneFocusNode: phoneSetupFocusNode,
                enabled: !isSubmitting,
                usesScreenKeyboard: usesAccessoryInput,
                onPhoneSetup: onPhoneSetup,
                onToggleInputMethod: onToggleInputMethod,
              ),
              SizedBox(height: fieldSpacing),
            ],
            if (isServerStep) ...[
              _ScaledFieldWidth(
                widthFactor: fieldWidthFactor,
                child: _OnboardingTextField(
                  controller: serverController,
                  focusNode: serverFieldFocusNode,
                  enabled: !isSubmitting,
                  textInputAction: TextInputAction.done,
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  enableSuggestions: false,
                  style: fieldTextStyle,
                  readOnly: usesAccessoryInput,
                  keyboardFocusNode: serverKeyboardFocusNode,
                  onSubmitted: !isSubmitting ? (_) => onPrimaryAction() : null,
                  decoration: const InputDecoration(
                    labelText: 'Immich server URL',
                    hintText: 'https://photos.example.com',
                  ),
                ),
              ),
              if (activeKeyboardField == OnboardingKeyboardField.server) ...[
                SizedBox(height: fieldSpacing),
                if (inputMethod == OnboardingInputMethod.tvKeyboard)
                  _ScaledFieldWidth(
                    widthFactor: fieldWidthFactor,
                    child: OnScreenKeyboard(
                      controller: serverController,
                      focusNode: serverFieldFocusNode,
                      firstKeyFocusNode: serverKeyboardFocusNode,
                      type: OnScreenKeyboardType.url,
                      onUseSystemKeyboard: onToggleInputMethod,
                      enabled: !isSubmitting,
                      doneLabel: 'Next',
                      onDone: onPrimaryAction,
                    ),
                  ),
              ],
            ] else if (isAuthMethodStep) ...[
              _ScaledFieldWidth(
                widthFactor: fieldWidthFactor,
                child: _AuthMethodSelector(
                  selectedMethod: state.authMethod,
                  passwordFocusNode: passwordAuthMethodFocusNode,
                  apiKeyFocusNode: apiKeyAuthMethodFocusNode,
                  enabled: !isSubmitting,
                  onSelected: onAuthMethodChanged,
                ),
              ),
              SizedBox(height: fieldSpacing),
              Text(
                'Choose how this profile should connect to your Immich server.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: ZoraColors.textSecondary,
                  fontSize: 12.6,
                  height: 1.45,
                ),
              ),
            ] else if (isCredentialsStep) ...[
              if (isPasswordMode) ...[
                _ScaledFieldWidth(
                  widthFactor: fieldWidthFactor,
                  child: _OnboardingTextField(
                    controller: emailController,
                    focusNode: emailFieldFocusNode,
                    enabled: !isSubmitting,
                    textInputAction: TextInputAction.next,
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    enableSuggestions: false,
                    style: fieldTextStyle,
                    readOnly: usesAccessoryInput,
                    keyboardFocusNode: emailKeyboardFocusNode,
                    onSubmitted: (_) => onEmailNext(),
                    decoration: const InputDecoration(labelText: 'Email'),
                  ),
                ),
                if (activeKeyboardField == OnboardingKeyboardField.email) ...[
                  SizedBox(height: fieldSpacing),
                  if (inputMethod == OnboardingInputMethod.tvKeyboard)
                    _ScaledFieldWidth(
                      widthFactor: fieldWidthFactor,
                      child: OnScreenKeyboard(
                        controller: emailController,
                        focusNode: emailFieldFocusNode,
                        firstKeyFocusNode: emailKeyboardFocusNode,
                        type: OnScreenKeyboardType.email,
                        onUseSystemKeyboard: onToggleInputMethod,
                        enabled: !isSubmitting,
                        doneLabel: 'Next',
                        onDone: onEmailNext,
                      ),
                    ),
                ],
                SizedBox(height: fieldSpacing),
                _ScaledFieldWidth(
                  widthFactor: fieldWidthFactor,
                  child: Row(
                    children: [
                      Expanded(
                        child: _OnboardingTextField(
                          controller: passwordController,
                          focusNode: passwordFieldFocusNode,
                          enabled: !isSubmitting,
                          obscureText: obscurePassword,
                          autocorrect: false,
                          enableSuggestions: false,
                          style: fieldTextStyle,
                          textInputAction: TextInputAction.done,
                          readOnly: usesAccessoryInput,
                          keyboardFocusNode: passwordKeyboardFocusNode,
                          onSubmitted: !isSubmitting
                              ? (_) => onPrimaryAction()
                              : null,
                          decoration: const InputDecoration(
                            labelText: 'Password',
                          ),
                        ),
                      ),
                      const SizedBox(width: Space.s8),
                      ZoraIconButton(
                        focusNode: passwordRevealFocusNode,
                        icon: obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        label: obscurePassword
                            ? 'Show password'
                            : 'Hide password',
                        onPressed: isSubmitting
                            ? null
                            : onTogglePasswordVisibility,
                      ),
                    ],
                  ),
                ),
                if (activeKeyboardField ==
                    OnboardingKeyboardField.password) ...[
                  SizedBox(height: fieldSpacing),
                  if (inputMethod == OnboardingInputMethod.tvKeyboard)
                    _ScaledFieldWidth(
                      widthFactor: fieldWidthFactor,
                      child: OnScreenKeyboard(
                        controller: passwordController,
                        focusNode: passwordFieldFocusNode,
                        firstKeyFocusNode: passwordKeyboardFocusNode,
                        onUseSystemKeyboard: onToggleInputMethod,
                        enabled: !isSubmitting,
                        doneLabel: 'Continue',
                        onDone: onPrimaryAction,
                      ),
                    ),
                ],
              ] else ...[
                _ScaledFieldWidth(
                  widthFactor: fieldWidthFactor,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _OnboardingTextField(
                          controller: apiKeyController,
                          focusNode: apiKeyFieldFocusNode,
                          enabled: !isSubmitting,
                          textInputAction: TextInputAction.done,
                          autocorrect: false,
                          enableSuggestions: false,
                          style: fieldTextStyle,
                          readOnly: usesAccessoryInput,
                          keyboardFocusNode: apiKeyKeyboardFocusNode,
                          onSubmitted: !isSubmitting
                              ? (_) => onPrimaryAction()
                              : null,
                          decoration: const InputDecoration(
                            labelText: 'API key',
                            hintText: 'Paste your personal API key',
                          ),
                        ),
                      ),
                      const SizedBox(width: Space.s8),
                      ZoraIconButton(
                        focusNode: apiKeyPasteFocusNode,
                        icon: Icons.content_paste_rounded,
                        label: 'Paste',
                        onPressed: isSubmitting
                            ? null
                            : () async {
                                final data = await Clipboard.getData(
                                  Clipboard.kTextPlain,
                                );
                                final text = data?.text?.trim();
                                if (text == null || text.isEmpty) return;
                                apiKeyController.text = text;
                                apiKeyFieldFocusNode.requestFocus();
                              },
                      ),
                    ],
                  ),
                ),
                if (activeKeyboardField == OnboardingKeyboardField.apiKey) ...[
                  SizedBox(height: fieldSpacing),
                  if (inputMethod == OnboardingInputMethod.tvKeyboard)
                    _ScaledFieldWidth(
                      widthFactor: fieldWidthFactor,
                      child: OnScreenKeyboard(
                        controller: apiKeyController,
                        focusNode: apiKeyFieldFocusNode,
                        firstKeyFocusNode: apiKeyKeyboardFocusNode,
                        onUseSystemKeyboard: onToggleInputMethod,
                        enabled: !isSubmitting,
                        doneLabel: 'Continue',
                        onDone: onPrimaryAction,
                      ),
                    ),
                ],
              ],
            ] else ...[
              Column(
                children: [
                  _ScaledFieldWidth(
                    widthFactor: fieldWidthFactor,
                    child: _TvPinStep(
                      title: isConfirmingPin
                          ? 'Confirm your 4-digit PIN'
                          : 'Create a 4-digit PIN',
                      caption: isConfirmingPin
                          ? 'Enter the same four digits again, or choose Skip PIN.'
                          : 'Optional. Use the PIN you want to unlock this profile on TV, or choose Skip PIN.',
                      titleStyle: pinPromptStyle,
                      captionStyle: pinCaptionStyle,
                      controller: isConfirmingPin
                          ? confirmPinController
                          : pinController,
                      focusNode: isConfirmingPin
                          ? confirmPinFieldFocusNode
                          : pinFieldFocusNode,
                      keyboardFocusNode: isConfirmingPin
                          ? confirmPinKeyboardFocusNode
                          : pinKeyboardFocusNode,
                      fieldTextStyle: fieldTextStyle,
                      enabled: !isSubmitting,
                    ),
                  ),
                  SizedBox(height: fieldSpacing),
                  if (activeKeyboardField ==
                      (isConfirmingPin
                          ? OnboardingKeyboardField.confirmPin
                          : OnboardingKeyboardField.pin)) ...[
                    SizedBox(height: fieldSpacing),
                    _ScaledFieldWidth(
                      widthFactor: fieldWidthFactor,
                      child: OnScreenKeyboard(
                        controller: isConfirmingPin
                            ? confirmPinController
                            : pinController,
                        focusNode: isConfirmingPin
                            ? confirmPinFieldFocusNode
                            : pinFieldFocusNode,
                        firstKeyFocusNode: isConfirmingPin
                            ? confirmPinKeyboardFocusNode
                            : pinKeyboardFocusNode,
                        type: OnScreenKeyboardType.numeric,
                        enabled: !isSubmitting,
                        allowDecimal: false,
                        showDecimalButton: false,
                        showDoneButton: true,
                        maxLength: 4,
                        onMaxLengthReached: !isSubmitting
                            ? onPrimaryAction
                            : null,
                        doneLabel: 'Skip',
                        onDone: !isSubmitting ? onSkipPin : null,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The other ways to enter details: a phone, or the platform keyboard
/// (voice typing, the Google TV phone keyboard, a USB keyboard's IME).
class _InputAlternatives extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: Space.s8,
      runSpacing: Space.s8,
      children: [
        ZoraButton(
          focusNode: phoneFocusNode,
          variant: ZoraButtonVariant.quiet,
          icon: Icons.qr_code_2_rounded,
          label: 'Type on your phone',
          onPressed: enabled ? onPhoneSetup : null,
        ),
        ZoraButton(
          variant: ZoraButtonVariant.quiet,
          icon: usesScreenKeyboard
              ? Icons.keyboard_alt_outlined
              : Icons.keyboard_rounded,
          label: usesScreenKeyboard
              ? 'Use system keyboard'
              : 'Use screen keyboard',
          onPressed: enabled ? onToggleInputMethod : null,
        ),
      ],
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

  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (readOnly) {
      final isEnter =
          key == LogicalKeyboardKey.enter ||
          key == LogicalKeyboardKey.numpadEnter;
      if (isEnter && onSubmitted != null) {
        if (event is KeyDownEvent) onSubmitted!(controller.text);
        return KeyEventResult.handled;
      }
      final keyboard = keyboardFocusNode;
      if (keyboard != null &&
          (key == LogicalKeyboardKey.arrowDown || isTvSelectKey(key))) {
        if (event is KeyDownEvent) keyboard.requestFocus();
        return KeyEventResult.handled;
      }
      // There is no caret to move with the remote, so every arrow moves
      // focus. Left to the text field, arrows would move the caret instead
      // and focus would never leave.
      return _moveFocus(key, const {
        TraversalDirection.up,
        TraversalDirection.down,
        TraversalDirection.left,
        TraversalDirection.right,
      });
    }
    return _moveFocus(key, const {
      TraversalDirection.up,
      TraversalDirection.down,
    });
  }

  KeyEventResult _moveFocus(
    LogicalKeyboardKey key,
    Set<TraversalDirection> allowed,
  ) {
    final direction = switch (key) {
      LogicalKeyboardKey.arrowUp => TraversalDirection.up,
      LogicalKeyboardKey.arrowDown => TraversalDirection.down,
      LogicalKeyboardKey.arrowLeft => TraversalDirection.left,
      LogicalKeyboardKey.arrowRight => TraversalDirection.right,
      _ => null,
    };
    if (direction == null || !allowed.contains(direction)) {
      return KeyEventResult.ignored;
    }
    focusNode.focusInDirection(direction);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: _onKey,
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
    required this.enabled,
    required this.onSelected,
  });

  final ImmichAuthMethod selectedMethod;
  final FocusNode passwordFocusNode;
  final FocusNode apiKeyFocusNode;
  final bool enabled;
  final ValueChanged<ImmichAuthMethod> onSelected;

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
