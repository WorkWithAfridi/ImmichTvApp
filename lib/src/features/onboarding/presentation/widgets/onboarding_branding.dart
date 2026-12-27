import 'package:flutter/material.dart';

import '../../../../core/domain/entities/immich_auth_method.dart';
import '../../../../core/design_system/foundations/app_scale.dart';
import '../view_models/onboarding_state.dart';
import '../../../../core/design_system/foundations/zora_colors.dart';

class OnboardingBranding extends StatelessWidget {
  const OnboardingBranding({
    super.key,
    required this.theme,
    required this.state,
  });

  final ThemeData theme;
  final OnboardingState state;

  @override
  Widget build(BuildContext context) {
    final viewportSize = MediaQuery.sizeOf(context);
    final scale = AppScale.of(context);
    final isTvLayout = scale.isTvLayout;
    final description = switch (state.step) {
      OnboardingStep.server =>
        'Enter your Immich Server URL to connect this TV and continue to sign in.',
      OnboardingStep.authMethod =>
        'Choose whether this profile should sign in with your Immich account password or connect using a personal API key.',
      OnboardingStep.credentials => switch (state.authMethod) {
        ImmichAuthMethod.password =>
          'Your server is ready. Enter your Immich account email and password to continue.',
        ImmichAuthMethod.apiKey =>
          'Your server is ready. Paste your personal Immich API key to continue.',
      },
      OnboardingStep.pin =>
        'Optionally set a 4-digit PIN to protect this profile. You can skip it now and change this later in Settings.',
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Image.asset(
          'assets/png/tv-banner-icon.png',
          width: scale.sizeOf(isTvLayout ? 420 : 320, min: 220, max: 440),
          fit: BoxFit.contain,
        ),
        SizedBox(height: scale.space(12, min: 10, max: 16)),
        ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: (viewportSize.width * (isTvLayout ? 0.5 : 0.78)).clamp(
              320.0,
              780.0,
            ),
          ),
          child: Text(
            description,
            textAlign: TextAlign.center,
            style:
                (isTvLayout
                        ? theme.textTheme.titleLarge
                        : theme.textTheme.titleMedium)
                    ?.copyWith(
                      color: ZoraColors.textSecondary,
                      height: 1.5,
                      fontSize: scale.text(20, min: 16, max: 22),
                    ),
          ),
        ),
      ],
    );
  }
}
