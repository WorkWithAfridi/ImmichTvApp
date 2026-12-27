import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/design_system/foundations/app_focus_decoration.dart';
import '../../../../core/tv/tv_focusable.dart';
import 'onboarding_input_method.dart';
import '../../../../core/design_system/foundations/zora_colors.dart';
import '../../../../core/design_system/foundations/zora_layout.dart';

class OnboardingInputSelector extends StatelessWidget {
  const OnboardingInputSelector({
    super.key,
    required this.theme,
    required this.selectedMethod,
    required this.isTvLayout,
    required this.tvFocusNode,
    required this.nativeFocusNode,
    required this.phoneFocusNode,
    required this.onMethodSelected,
    required this.onPhoneSetup,
  });

  final ThemeData theme;
  final OnboardingInputMethod selectedMethod;
  final bool isTvLayout;
  final FocusNode tvFocusNode;
  final FocusNode nativeFocusNode;
  final FocusNode phoneFocusNode;
  final ValueChanged<OnboardingInputMethod> onMethodSelected;
  final VoidCallback onPhoneSetup;

  @override
  Widget build(BuildContext context) {
    return Shortcuts(
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.arrowLeft):
            _MoveSelectorFocusIntent.left(),
        SingleActivator(LogicalKeyboardKey.arrowRight):
            _MoveSelectorFocusIntent.right(),
        SingleActivator(LogicalKeyboardKey.arrowDown):
            _MoveSelectorFocusIntent.down(),
        SingleActivator(LogicalKeyboardKey.arrowUp):
            _MoveSelectorFocusIntent.up(),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          _MoveSelectorFocusIntent: CallbackAction<_MoveSelectorFocusIntent>(
            onInvoke: (intent) {
              switch (intent.direction) {
                case TraversalDirection.left:
                  if (phoneFocusNode.hasFocus) {
                    nativeFocusNode.requestFocus();
                  } else if (nativeFocusNode.hasFocus) {
                    tvFocusNode.requestFocus();
                  }
                case TraversalDirection.right:
                  if (tvFocusNode.hasFocus) {
                    nativeFocusNode.requestFocus();
                  } else if (nativeFocusNode.hasFocus) {
                    phoneFocusNode.requestFocus();
                  }
                case TraversalDirection.down:
                  if (!isTvLayout) {
                    if (tvFocusNode.hasFocus) {
                      nativeFocusNode.requestFocus();
                    } else if (nativeFocusNode.hasFocus) {
                      phoneFocusNode.requestFocus();
                    }
                  }
                case TraversalDirection.up:
                  if (!isTvLayout) {
                    if (phoneFocusNode.hasFocus) {
                      nativeFocusNode.requestFocus();
                    } else if (nativeFocusNode.hasFocus) {
                      tvFocusNode.requestFocus();
                    }
                  }
              }
              return null;
            },
          ),
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              'Select input method',
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(
                color: ZoraColors.text,
                fontWeight: FontWeight.w800,
                fontSize: 23.4,
              ),
            ),
            SizedBox(height: 6.7),
            Text(
              'Choose how you want to enter your server details.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: ZoraColors.textSecondary,
                fontSize: 12.6,
              ),
            ),
            SizedBox(height: 20.2),
            LayoutBuilder(
              builder: (context, constraints) {
                final spacing = 10.1;
                final isStacked = !isTvLayout && constraints.maxWidth < 880;
                final cardWidth = isTvLayout
                    ? ((constraints.maxWidth - spacing * 2) / 3)
                    : isStacked
                    ? constraints.maxWidth
                    : ((constraints.maxWidth - spacing) / 2).clamp(
                        180.0,
                        360.0,
                      );

                return Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  alignment: WrapAlignment.center,
                  children: [
                    SizedBox(
                      width: cardWidth,
                      child: _InputMethodCard(
                        focusNode: tvFocusNode,
                        title: 'Screen keyboard',
                        description: 'Type with your remote',
                        icon: Icons.keyboard_rounded,
                        selected:
                            selectedMethod == OnboardingInputMethod.tvKeyboard,
                        onPressed: () =>
                            onMethodSelected(OnboardingInputMethod.tvKeyboard),
                        onMoveRight: isStacked && !isTvLayout
                            ? null
                            : () => nativeFocusNode.requestFocus(),
                        onMoveUp: null,
                        onMoveDown: isTvLayout
                            ? null
                            : () => nativeFocusNode.requestFocus(),
                      ),
                    ),
                    SizedBox(
                      width: cardWidth,
                      child: _InputMethodCard(
                        focusNode: nativeFocusNode,
                        title: 'Device keyboard',
                        description: 'Use a connected keyboard',
                        icon: Icons.keyboard_alt_rounded,
                        selected:
                            selectedMethod ==
                            OnboardingInputMethod.nativeKeyboard,
                        onPressed: () => onMethodSelected(
                          OnboardingInputMethod.nativeKeyboard,
                        ),
                        onMoveLeft: () => tvFocusNode.requestFocus(),
                        onMoveRight: () => phoneFocusNode.requestFocus(),
                        onMoveUp: isTvLayout
                            ? null
                            : () => tvFocusNode.requestFocus(),
                        onMoveDown: isTvLayout
                            ? null
                            : () => phoneFocusNode.requestFocus(),
                      ),
                    ),
                    SizedBox(
                      width: cardWidth,
                      child: _InputMethodCard(
                        focusNode: phoneFocusNode,
                        title: 'Use phone',
                        description: 'Scan to type on your phone',
                        icon: Icons.qr_code_2_rounded,
                        selected: false,
                        onPressed: onPhoneSetup,
                        onMoveLeft: isStacked && !isTvLayout
                            ? null
                            : () => nativeFocusNode.requestFocus(),
                        onMoveRight: null,
                        onMoveUp: isTvLayout
                            ? null
                            : () => nativeFocusNode.requestFocus(),
                        onMoveDown: null,
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _InputMethodCard extends StatelessWidget {
  const _InputMethodCard({
    required this.focusNode,
    required this.title,
    required this.description,
    required this.icon,
    required this.selected,
    required this.onPressed,
    this.onMoveLeft,
    this.onMoveRight,
    this.onMoveUp,
    this.onMoveDown,
  });

  final FocusNode focusNode;
  final String title;
  final String description;
  final IconData icon;
  final bool selected;
  final VoidCallback onPressed;
  final VoidCallback? onMoveLeft;
  final VoidCallback? onMoveRight;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Focus(
      onKeyEvent: (_, event) {
        if (event is! KeyDownEvent) {
          return KeyEventResult.ignored;
        }
        switch (event.logicalKey) {
          case LogicalKeyboardKey.arrowLeft:
            onMoveLeft?.call();
            return onMoveLeft == null
                ? KeyEventResult.ignored
                : KeyEventResult.handled;
          case LogicalKeyboardKey.arrowRight:
            onMoveRight?.call();
            return onMoveRight == null
                ? KeyEventResult.ignored
                : KeyEventResult.handled;
          case LogicalKeyboardKey.arrowUp:
            onMoveUp?.call();
            return onMoveUp == null
                ? KeyEventResult.ignored
                : KeyEventResult.handled;
          case LogicalKeyboardKey.arrowDown:
            onMoveDown?.call();
            return onMoveDown == null
                ? KeyEventResult.ignored
                : KeyEventResult.handled;
          default:
            return KeyEventResult.ignored;
        }
      },
      child: TvFocusable(
        focusNode: focusNode,
        onPressed: onPressed,
        builder: (_, focusState) {
          final isActive = focusState.isActive || selected;

          return AnimatedContainer(
            duration: ZoraMotion.state,
            padding: EdgeInsets.all(10.1),
            decoration: AppFocusDecoration.surface(
              isFocused: focusState.isFocused,
              isActive: isActive,
              isSelected: selected,
              backgroundColor: ZoraColors.surfaceRaised,
              activeBackgroundColor: ZoraColors.surfaceSubtle,
              selectedBackgroundColor: ZoraColors.surfaceSubtle,
              borderRadius: BorderRadius.circular(Radii.card),
            ),
            child: Stack(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AnimatedScale(
                      duration: ZoraMotion.state,
                      scale: focusState.isFocused ? 1.08 : 1,
                      child: AnimatedContainer(
                        duration: ZoraMotion.state,
                        width: 42.0,
                        height: 42.0,
                        decoration: BoxDecoration(
                          color: focusState.isFocused || selected
                              ? ZoraColors.focus.withValues(alpha: 0.2)
                              : ZoraColors.surfaceSubtle,
                          borderRadius: BorderRadius.circular(Radii.control),
                        ),
                        child: Icon(icon, color: ZoraColors.text, size: 23.0),
                      ),
                    ),
                    SizedBox(height: 10.1),
                    Text(
                      title,
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: ZoraColors.text,
                        fontWeight: FontWeight.w800,
                        fontSize: 14.4,
                      ),
                    ),
                    SizedBox(height: 4.2),
                    Text(
                      description,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: ZoraColors.textSecondary,
                        height: 1.25,
                        fontSize: 10.3,
                      ),
                    ),
                  ],
                ),
                if (selected)
                  Positioned(
                    top: 0,
                    right: 0,
                    child: Container(
                      width: 20.2,
                      height: 20.2,
                      decoration: const BoxDecoration(
                        color: ZoraColors.focus,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.check_rounded,
                        color: ZoraColors.text,
                        size: 14.0,
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _MoveSelectorFocusIntent extends Intent {
  const _MoveSelectorFocusIntent(this.direction);

  const _MoveSelectorFocusIntent.left() : direction = TraversalDirection.left;

  const _MoveSelectorFocusIntent.right() : direction = TraversalDirection.right;

  const _MoveSelectorFocusIntent.down() : direction = TraversalDirection.down;

  const _MoveSelectorFocusIntent.up() : direction = TraversalDirection.up;

  final TraversalDirection direction;
}
