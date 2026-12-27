import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../../core/domain/entities/saved_profile.dart';
import '../../../../core/domain/repositories/auth_repository.dart';
import '../../../../core/design_system/components/on_screen_keyboard/on_screen_keyboard.dart';
import '../../../../core/design_system/components/zora_buttons.dart';
import '../../../../core/design_system/components/zora_pin_slots.dart';
import '../../../../core/design_system/foundations/zora_colors.dart';
import '../../../../core/design_system/foundations/zora_layout.dart';
import '../../../../core/design_system/foundations/zora_typography.dart';
import 'profile_tile.dart';

class PinUnlockScreen extends StatefulWidget {
  const PinUnlockScreen({super.key, required this.profile});

  final SavedProfile profile;

  @override
  State<PinUnlockScreen> createState() => _PinUnlockScreenState();
}

class _PinUnlockScreenState extends State<PinUnlockScreen> {
  final TextEditingController _pinController = TextEditingController();
  final FocusNode _pinKeyboardFocusNode = FocusNode(debugLabel: 'pin.keyboard');
  bool _isSubmitting = false;
  String? _errorMessage;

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
                            child: _isSubmitting
                                ? const SizedBox.square(
                                    dimension: TvMetrics.iconSizeSmall,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : _errorMessage != null
                                ? ZoraInlineError(_errorMessage!)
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
                      enabled: !_isSubmitting,
                      allowDecimal: false,
                      showDecimalButton: false,
                      showDoneButton: false,
                      includeSafeAreaBottomPadding: false,
                      maxLength: 4,
                      onChanged: (_) => _handleDigitChanged(),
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
    if (_errorMessage != null) {
      setState(() => _errorMessage = null);
    }
    if (_pinController.text.length == 4 && !_isSubmitting) {
      unawaited(_submit());
    }
  }

  void _handleDigitChanged() {
    if (_errorMessage != null) {
      setState(() => _errorMessage = null);
    } else {
      setState(() {});
    }
  }

  Future<void> _submit() async {
    final pin = _pinController.text;
    if (pin.length != 4 || _isSubmitting) {
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final session = await context
          .read<AuthRepository>()
          .signInWithSavedProfile(profileId: widget.profile.id, pin: pin);
      if (!mounted) {
        return;
      }

      Navigator.of(context).pop(session);
    } catch (error) {
      _pinController.clear();
      setState(() {
        _isSubmitting = false;
        _errorMessage = error is AppException
            ? error.message
            : 'We could not unlock that profile right now.';
      });
      // The keys were disabled while checking; focus them once re-enabled.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _pinKeyboardFocusNode.requestFocus();
      });
    }
  }
}
