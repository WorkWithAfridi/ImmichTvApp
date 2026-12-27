import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/domain/entities/immich_auth_method.dart';
import '../../../../core/design_system/foundations/app_focus_decoration.dart';
import '../../../../core/design_system/foundations/app_scale.dart';
import '../../../../core/tv/tv_focusable.dart';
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
    required this.backToInputSelectorFocusNode,
    required this.isConfirmingPin,
    required this.activeKeyboardField,
    required this.inputMethod,
    required this.onAuthMethodChanged,
    required this.onEmailNext,
    required this.onPrimaryAction,
    required this.onSkipPin,
    required this.onBackToInputSelector,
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
  final FocusNode backToInputSelectorFocusNode;
  final bool isConfirmingPin;
  final OnboardingKeyboardField? activeKeyboardField;
  final OnboardingInputMethod inputMethod;
  final ValueChanged<ImmichAuthMethod> onAuthMethodChanged;
  final VoidCallback onEmailNext;
  final VoidCallback onPrimaryAction;
  final VoidCallback onSkipPin;
  final VoidCallback onBackToInputSelector;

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
    final scale = AppScale.of(context);
    final typographyScale = scale.typographyScale;
    final isCompactWidth = scale.isCompactWidth;
    final usesAccessoryInput = inputMethod == OnboardingInputMethod.tvKeyboard;
    final isSystemKeyboardVisible = MediaQuery.viewInsetsOf(context).bottom > 0;
    final isSubmitting = state.isBusy;
    final isServerStep = state.step == OnboardingStep.server;
    final isAuthMethodStep = state.step == OnboardingStep.authMethod;
    final isCredentialsStep = state.step == OnboardingStep.credentials;
    final isPasswordMode = state.authMethod == ImmichAuthMethod.password;

    final fieldTextStyle =
        (isTvLayout ? theme.textTheme.titleMedium : theme.textTheme.bodyLarge)
            ?.copyWith(fontSize: scale.text(18, min: 15, max: 22));
    final pinPromptStyle =
        (isTvLayout ? theme.textTheme.titleLarge : theme.textTheme.titleMedium)
            ?.copyWith(
              fontWeight: FontWeight.w700,
              fontSize: scale.text(22, min: 18, max: 26),
            );
    final pinCaptionStyle = theme.textTheme.bodyMedium?.copyWith(
      color: ZoraColors.textSecondary,
      fontSize: scale.text(15, min: 13, max: 17),
      height: 1.45,
    );
    final fieldSpacing = scale.space(14, min: 10, max: 18);
    final statusPadding = scale.space(16, min: 14, max: 20);
    final fieldWidthFactor = isTvLayout
        ? 0.82
        : isCompactWidth
        ? 0.94
        : 0.86;

    return Theme(
      data: theme.copyWith(
        inputDecorationTheme: theme.inputDecorationTheme.copyWith(
          contentPadding: EdgeInsets.symmetric(
            horizontal: scale.space(18, min: 16, max: 22),
            vertical: scale.space(16, min: 14, max: 18),
          ),
          labelStyle:
              (isTvLayout
                      ? theme.textTheme.titleSmall
                      : theme.textTheme.bodyLarge)
                  ?.copyWith(fontSize: scale.text(16, min: 14, max: 18)),
          hintStyle:
              (isTvLayout
                      ? theme.textTheme.titleSmall
                      : theme.textTheme.bodyLarge)
                  ?.copyWith(
                    color: ZoraColors.textMuted,
                    fontSize: scale.text(16, min: 14, max: 18),
                  ),
        ),
      ),
      child: DefaultTextStyle.merge(
        style: (theme.textTheme.bodyLarge ?? const TextStyle()).copyWith(
          fontSize: scale.text(16, min: 14, max: 18),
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
              _ScaledFieldWidth(
                widthFactor: fieldWidthFactor,
                child: _BackToInputSelectorButton(
                  focusNode: backToInputSelectorFocusNode,
                  enabled: !isSubmitting,
                  nextFocusNode: isServerStep
                      ? serverFieldFocusNode
                      : isPasswordMode
                      ? emailFieldFocusNode
                      : apiKeyFieldFocusNode,
                  onPressed: onBackToInputSelector,
                ),
              ),
              SizedBox(height: fieldSpacing),
            ],
            if (isServerStep) ...[
              _ScaledFieldWidth(
                widthFactor: fieldWidthFactor,
                child: _OnboardingTextField(
                  controller: serverController,
                  focusNode: serverFieldFocusNode,
                  previousFocusNode: backToInputSelectorFocusNode,
                  enabled: !isSubmitting,
                  textInputAction: TextInputAction.done,
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  enableSuggestions: false,
                  style: fieldTextStyle,
                  readOnly: usesAccessoryInput,
                  keyboardFocusNode: serverKeyboardFocusNode,
                  lockDirectionalFocusToKeyboard: isSystemKeyboardVisible,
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
                  onMoveDown: () {
                    if (isPasswordMode) {
                      emailFieldFocusNode.requestFocus();
                    } else {
                      apiKeyFieldFocusNode.requestFocus();
                    }
                  },
                ),
              ),
              SizedBox(height: fieldSpacing),
              Text(
                'Choose how this profile should connect to your Immich server.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: ZoraColors.textSecondary,
                  fontSize: scale.text(14, min: 12, max: 16),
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
                    previousFocusNode: backToInputSelectorFocusNode,
                    nextFocusNode: passwordFieldFocusNode,
                    enabled: !isSubmitting,
                    textInputAction: TextInputAction.next,
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    enableSuggestions: false,
                    style: fieldTextStyle,
                    readOnly: usesAccessoryInput,
                    keyboardFocusNode: emailKeyboardFocusNode,
                    lockDirectionalFocusToKeyboard: isSystemKeyboardVisible,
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
                        enabled: !isSubmitting,
                        doneLabel: 'Next',
                        onDone: onEmailNext,
                      ),
                    ),
                ],
                SizedBox(height: fieldSpacing),
                _ScaledFieldWidth(
                  widthFactor: fieldWidthFactor,
                  child: _OnboardingTextField(
                    controller: passwordController,
                    focusNode: passwordFieldFocusNode,
                    previousFocusNode: emailFieldFocusNode,
                    enabled: !isSubmitting,
                    obscureText: true,
                    autocorrect: false,
                    enableSuggestions: false,
                    style: fieldTextStyle,
                    textInputAction: TextInputAction.next,
                    readOnly: usesAccessoryInput,
                    keyboardFocusNode: passwordKeyboardFocusNode,
                    lockDirectionalFocusToKeyboard: isSystemKeyboardVisible,
                    onSubmitted: !isSubmitting
                        ? (_) => onPrimaryAction()
                        : null,
                    decoration: const InputDecoration(labelText: 'Password'),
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
                          previousFocusNode: backToInputSelectorFocusNode,
                          nextFocusNode: apiKeyPasteFocusNode,
                          enabled: !isSubmitting,
                          textInputAction: TextInputAction.done,
                          autocorrect: false,
                          enableSuggestions: false,
                          style: fieldTextStyle,
                          readOnly: usesAccessoryInput,
                          keyboardFocusNode: apiKeyKeyboardFocusNode,
                          lockDirectionalFocusToKeyboard:
                              isSystemKeyboardVisible,
                          onSubmitted: !isSubmitting
                              ? (_) => onPrimaryAction()
                              : null,
                          decoration: const InputDecoration(
                            labelText: 'API key',
                            hintText: 'Paste your personal API key',
                          ),
                        ),
                      ),
                      SizedBox(width: scale.space(Space.s8, min: 8, max: 8)),
                      _ApiKeyPasteButton(
                        focusNode: apiKeyPasteFocusNode,
                        enabled: !isSubmitting,
                        onPressed: () async {
                          final data = await Clipboard.getData(
                            Clipboard.kTextPlain,
                          );
                          final text = data?.text?.trim();
                          if (text == null || text.isEmpty) {
                            return;
                          }
                          apiKeyController.text = text;
                          apiKeyFieldFocusNode.requestFocus();
                        },
                        onMoveLeft: () => apiKeyFieldFocusNode.requestFocus(),
                        onMoveDown: () {
                          if (inputMethod == OnboardingInputMethod.tvKeyboard) {
                            apiKeyKeyboardFocusNode.requestFocus();
                            return;
                          }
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

class _BackToInputSelectorButton extends StatelessWidget {
  const _BackToInputSelectorButton({
    required this.focusNode,
    required this.enabled,
    required this.nextFocusNode,
    required this.onPressed,
  });

  final FocusNode focusNode;
  final bool enabled;
  final FocusNode nextFocusNode;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scale = AppScale.of(context);

    return Focus(
      onKeyEvent: (_, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.arrowDown) {
          nextFocusNode.requestFocus();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: TvFocusable(
        focusNode: focusNode,
        enabled: enabled,
        onPressed: enabled ? onPressed : null,
        builder: (_, state) => AnimatedContainer(
          duration: ZoraMotion.state,
          width: double.infinity,
          padding: EdgeInsets.symmetric(
            horizontal: scale.space(18, min: 16, max: 22),
            vertical: scale.space(14, min: 12, max: 18),
          ),
          decoration: AppFocusDecoration.surface(
            isFocused: state.isFocused,
            isActive: state.isActive,
            backgroundColor: ZoraColors.surfaceRaised,
            activeBackgroundColor: ZoraColors.surfaceSubtle,
            borderRadius: BorderRadius.circular(
              scale.radius(Radii.control, min: 12, max: 18),
            ),
          ),
          child: Row(
            children: [
              Icon(
                Icons.arrow_back_rounded,
                color: ZoraColors.text,
                size: scale.sizeOf(20, min: 18, max: 22),
              ),
              SizedBox(width: scale.space(10, min: 8, max: 12)),
              Text(
                'Back to input method',
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: ZoraColors.text,
                  fontWeight: FontWeight.w700,
                  fontSize: scale.text(16, min: 14, max: 18),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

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
    this.previousFocusNode,
    this.nextFocusNode,
    this.style,
    this.onSubmitted,
    this.lockDirectionalFocusToKeyboard = false,
    this.obscureText = false,
    this.readOnly = false,
    this.keyboardFocusNode,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final FocusNode? previousFocusNode;
  final FocusNode? nextFocusNode;
  final bool enabled;
  final TextInputAction textInputAction;
  final TextInputType? keyboardType;
  final bool autocorrect;
  final bool enableSuggestions;
  final InputDecoration decoration;
  final TextStyle? style;
  final ValueChanged<String>? onSubmitted;
  final bool lockDirectionalFocusToKeyboard;
  final bool obscureText;
  final bool readOnly;
  final FocusNode? keyboardFocusNode;

  @override
  Widget build(BuildContext context) {
    if (readOnly && keyboardFocusNode != null) {
      return Focus(
        onKeyEvent: (_, event) {
          if (event is! KeyDownEvent) {
            return KeyEventResult.ignored;
          }
          final targetFocusNode = switch (event.logicalKey) {
            LogicalKeyboardKey.arrowUp => previousFocusNode,
            LogicalKeyboardKey.arrowDown => keyboardFocusNode,
            LogicalKeyboardKey.arrowRight => nextFocusNode,
            LogicalKeyboardKey.enter => keyboardFocusNode,
            LogicalKeyboardKey.select => keyboardFocusNode,
            LogicalKeyboardKey.space => keyboardFocusNode,
            _ => null,
          };
          if (targetFocusNode == null) {
            return KeyEventResult.ignored;
          }
          targetFocusNode.requestFocus();
          return KeyEventResult.handled;
        },
        child: TextField(
          controller: controller,
          focusNode: focusNode,
          enabled: enabled,
          readOnly: true,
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

    if (lockDirectionalFocusToKeyboard || readOnly) {
      return TextField(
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
      );
    }

    return TextField(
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
    required this.onMoveDown,
  });

  final ImmichAuthMethod selectedMethod;
  final FocusNode passwordFocusNode;
  final FocusNode apiKeyFocusNode;
  final bool enabled;
  final ValueChanged<ImmichAuthMethod> onSelected;
  final VoidCallback onMoveDown;

  @override
  Widget build(BuildContext context) {
    return Focus(
      onKeyEvent: (_, event) {
        if (event is! KeyDownEvent) {
          return KeyEventResult.ignored;
        }
        switch (event.logicalKey) {
          case LogicalKeyboardKey.arrowDown:
            if (passwordFocusNode.hasFocus) {
              apiKeyFocusNode.requestFocus();
            } else if (apiKeyFocusNode.hasFocus) {
              onMoveDown();
            } else {
              passwordFocusNode.requestFocus();
            }
            return KeyEventResult.handled;
          case LogicalKeyboardKey.arrowLeft:
          case LogicalKeyboardKey.arrowUp:
            if (apiKeyFocusNode.hasFocus) {
              passwordFocusNode.requestFocus();
              return KeyEventResult.handled;
            }
            return KeyEventResult.ignored;
          case LogicalKeyboardKey.arrowRight:
            if (!passwordFocusNode.hasFocus && !apiKeyFocusNode.hasFocus) {
              passwordFocusNode.requestFocus();
              return KeyEventResult.handled;
            }
            return KeyEventResult.ignored;
          default:
            return KeyEventResult.ignored;
        }
      },
      child: Column(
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
      ),
    );
  }
}

class _ApiKeyPasteButton extends StatelessWidget {
  const _ApiKeyPasteButton({
    required this.focusNode,
    required this.enabled,
    required this.onPressed,
    required this.onMoveLeft,
    required this.onMoveDown,
  });

  final FocusNode focusNode;
  final bool enabled;
  final VoidCallback onPressed;
  final VoidCallback onMoveLeft;
  final VoidCallback onMoveDown;

  @override
  Widget build(BuildContext context) {
    final scale = AppScale.of(context);

    return Focus(
      onKeyEvent: (_, event) {
        if (event is! KeyDownEvent) {
          return KeyEventResult.ignored;
        }
        switch (event.logicalKey) {
          case LogicalKeyboardKey.arrowLeft:
            onMoveLeft();
            return KeyEventResult.handled;
          case LogicalKeyboardKey.arrowDown:
            onMoveDown();
            return KeyEventResult.handled;
          default:
            return KeyEventResult.ignored;
        }
      },
      child: TvFocusable(
        focusNode: focusNode,
        enabled: enabled,
        onPressed: onPressed,
        builder: (_, focusState) {
          return AnimatedContainer(
            duration: ZoraMotion.state,
            width: scale.sizeOf(56, min: 52, max: 60),
            height: scale.sizeOf(56, min: 52, max: 60),
            decoration: BoxDecoration(
              color: focusState.isActive
                  ? ZoraColors.surfaceSubtle
                  : ZoraColors.surfaceRaised,
              borderRadius: BorderRadius.circular(
                scale.radius(Radii.control, min: 14, max: 16),
              ),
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
            child: Icon(
              Icons.content_paste_rounded,
              color: ZoraColors.text,
              size: scale.sizeOf(24, min: 20, max: 24),
            ),
          );
        },
      ),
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
    final scale = AppScale.of(context);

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
              padding: EdgeInsets.symmetric(
                horizontal: scale.space(16, min: 14, max: 18),
                vertical: scale.space(14, min: 12, max: 16),
              ),
              decoration: BoxDecoration(
                color: isHighlighted
                    ? ZoraColors.surfaceSubtle
                    : ZoraColors.surfaceRaised,
                borderRadius: BorderRadius.circular(
                  scale.radius(Radii.control, min: 14, max: 16),
                ),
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
