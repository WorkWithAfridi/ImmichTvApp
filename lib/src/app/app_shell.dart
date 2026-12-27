import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../features/bootstrap/presentation/bootstrap_screen.dart';
import '../features/app_flow/presentation/view_models/app_flow_view_model.dart';
import '../features/app_flow/presentation/view_models/app_flow_state.dart';
import '../features/onboarding/presentation/onboarding_screen.dart';
import '../features/profile_picker/presentation/profile_picker_screen.dart';
import '../features/home/presentation/home_screen.dart';
import '../features/remote_pairing/presentation/mobile_experience_shell.dart';

class AppShell extends StatelessWidget {
  const AppShell({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AppFlowViewModel, AppFlowState>(
      builder: (context, state) {
        final tvExperience = switch (state.stage) {
          AppStage.bootstrap => const BootstrapFlow(),
          AppStage.profilePicker => ProfilePickerScreen(
            profiles: state.profiles,
          ),
          AppStage.onboarding => const OnboardingFlow(),
          AppStage.home => HomeScreen(session: state.session!),
        };
        return MobileExperienceShell(tvExperience: tvExperience);
      },
    );
  }
}
