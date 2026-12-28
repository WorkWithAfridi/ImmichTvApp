import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/domain/entities/saved_profile.dart';
import '../../../../core/domain/repositories/auth_repository.dart';
import '../../../../core/design_system/components/on_screen_keyboard/on_screen_keyboard.dart';
import '../../../../core/design_system/components/zora_buttons.dart';
import '../../../../core/design_system/components/zora_pin_slots.dart';
import '../../../../core/design_system/foundations/zora_colors.dart';
import '../../../../core/design_system/foundations/zora_layout.dart';
import '../../../../core/design_system/foundations/zora_typography.dart';
import '../view_models/profile_unlock_view_model.dart';
import 'profile_tile.dart';

/// Asks for a saved profile's PIN and pops with the unlocked session.
class PinUnlockScreen extends StatelessWidget {
  const PinUnlockScreen({super.key, required this.profile});

  final SavedProfile profile;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) =>
          ProfileUnlockViewModel(context.read<AuthRepository>()),
      child: _PinUnlockView(profile: profile),
    );
  }
}

class _PinUnlockView extends StatefulWidget {
  const _PinUnlockView({required this.profile});

  final SavedProfile profile;

  @override
  State<_PinUnlockView> createState() => _PinUnlockViewState();
}

class _PinUnlockViewState extends State<_PinUnlockView> {
  final TextEditingController _pinController = TextEditingController();
  final FocusNode _pinKeyboardFocusNode = FocusNode(debugLabel: 'pin.keyboard');

  ProfileUnlockViewModel get _viewModel =>
      context.read<ProfileUnlockViewModel>();

  @override
  void initState() {
    super.initState();
    _pinController.addListener(_handlePinTextChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _pinKeyboardFocusNode.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _pinController.removeListener(_handlePinTextChanged);
    _pinController.dispose();
    _pinKeyboardFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ProfileUnlockViewModel, ProfileUnlockState>(
      listener: _onUnlockChanged,
      builder: (context, state) => _buildScreen(context, state),
    );
  }

  void _onUnlockChanged(BuildContext context, ProfileUnlockState state) {
    switch (state.status) {
      case ProfileUnlockStatus.unlocked:
        Navigator.of(context).pop(state.session);
      case ProfileUnlockStatus.failed:
        _pinController.clear();
        // The keys were disabled while checking; focus them once re-enabled.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _pinKeyboardFocusNode.requestFocus();
        });
      case ProfileUnlockStatus.idle || ProfileUnlockStatus.unlocking:
        break;
    }
  }

  Widget _buildScreen(BuildContext context, ProfileUnlockState state) {
    final isSubmitting = state.isUnlocking;
    final errorMessage = state.errorMessage;
    return Scaffold(
      backgroundColor: ZoraColors.canvas,
      body: Padding(
        padding: TvMetrics.safe,
        child: Stack(
          children: [
            Align(
              alignment: Alignment.topLeft,
              child: ZoraIconButton(
                icon: Icons.arrow_back_rounded,
                label: 'Back',
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ),
            Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 320,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ProfileAvatar(
                          initials: widget.profile.initials,
                          size: 88,
                        ),
                        const SizedBox(height: Space.s16),
                        Text(
                          widget.profile.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ZoraType.h2,
                        ),
                        const SizedBox(height: Space.s4),
                        Text(
                          'Enter your 4-digit PIN',
                          style: ZoraType.bodyLarge.copyWith(
                            color: ZoraColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: Space.s24),
                        ValueListenableBuilder<TextEditingValue>(
                          valueListenable: _pinController,
                          builder: (context, value, _) =>
                              ZoraPinSlots(filled: value.text.length),
                        ),
                        SizedBox(
                          height: 40,
                          child: Center(
                            child: isSubmitting
                                ? const SizedBox.square(
                                    dimension: TvMetrics.iconSizeSmall,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : errorMessage != null
                                ? ZoraInlineError(errorMessage)
                                : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: Space.s48),
                  SizedBox(
                    width: 280,
                    child: OnScreenKeyboard(
                      controller: _pinController,
                      firstKeyFocusNode: _pinKeyboardFocusNode,
                      type: OnScreenKeyboardType.numeric,
                      enabled: !isSubmitting,
                      allowDecimal: false,
                      showDecimalButton: false,
                      showDoneButton: false,
                      includeSafeAreaBottomPadding: false,
                      maxLength: 4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _handlePinTextChanged() {
    // Typing again clears the last error; the fourth digit submits.
    if (_pinController.text.isNotEmpty) _viewModel.clearError();
    if (_pinController.text.length == 4) {
      unawaited(_viewModel.unlock(widget.profile.id, pin: _pinController.text));
    }
  }
}
