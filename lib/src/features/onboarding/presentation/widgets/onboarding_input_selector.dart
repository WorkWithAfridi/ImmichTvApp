import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/design_system/foundations/app_colors.dart';
import '../../../../core/design_system/foundations/app_durations.dart';
import '../../../../core/design_system/foundations/app_focus_decoration.dart';
import '../../../../core/design_system/foundations/app_radii.dart';
import '../../../../core/design_system/foundations/app_scale.dart';
import '../../../../core/tv/tv_focusable.dart';
import 'onboarding_input_method.dart';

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
    final scale = AppScale.of(context);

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
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w800,
                fontSize: scale.text(26, min: 22, max: 30),
              ),
            ),
            SizedBox(height: scale.space(8, min: 6, max: 10)),
            Text(
              'Choose how you want to enter your server details.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppColors.textSecondary,
                fontSize: scale.text(14, min: 12, max: 16),
              ),
            ),
            SizedBox(height: scale.space(24, min: 16, max: 30)),
            LayoutBuilder(
              builder: (context, constraints) {
                final spacing = scale.space(12, min: 10, max: 16);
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
    final scale = AppScale.of(context);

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
            duration: AppDurations.normal,
            padding: EdgeInsets.all(scale.space(12, min: 10, max: 14)),
            decoration: AppFocusDecoration.surface(
              isFocused: focusState.isFocused,
              isActive: isActive,
              isSelected: selected,
              backgroundColor: AppColors.backgroundElevated,
              activeBackgroundColor: AppColors.surfaceMuted,
              selectedBackgroundColor: AppColors.surfaceMuted,
              borderRadius: BorderRadius.circular(
                scale.radius(AppRadii.lg, min: 16, max: 20),
              ),
            ),
            child: Stack(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AnimatedScale(
                      duration: AppDurations.normal,
                      scale: focusState.isFocused ? 1.08 : 1,
                      child: AnimatedContainer(
                        duration: AppDurations.normal,
                        width: scale.sizeOf(48, min: 42, max: 54),
                        height: scale.sizeOf(48, min: 42, max: 54),
                        decoration: BoxDecoration(
                          color: focusState.isFocused || selected
                              ? AppColors.focus.withValues(alpha: 0.2)
                              : AppColors.surfaceMuted,
                          borderRadius: BorderRadius.circular(
                            scale.radius(AppRadii.md, min: 12, max: 16),
                          ),
                        ),
                        child: Icon(
                          icon,
                          color: AppColors.textPrimary,
                          size: scale.sizeOf(27, min: 23, max: 31),
                        ),
                      ),
                    ),
                    SizedBox(height: scale.space(12, min: 8, max: 14)),
                    Text(
                      title,
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: scale.text(16, min: 14, max: 17),
                      ),
                    ),
                    SizedBox(height: scale.space(5, min: 3, max: 7)),
                    Text(
                      description,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppColors.textSecondary,
                        height: 1.25,
                        fontSize: scale.text(11.5, min: 10, max: 12),
                      ),
                    ),
                  ],
                ),
                if (selected)
                  Positioned(
                    top: 0,
                    right: 0,
                    child: Container(
                      width: scale.sizeOf(24, min: 20, max: 26),
                      height: scale.sizeOf(24, min: 20, max: 26),
                      decoration: const BoxDecoration(
                        color: AppColors.focus,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.check_rounded,
                        color: AppColors.textPrimary,
                        size: scale.sizeOf(16, min: 14, max: 18),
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
