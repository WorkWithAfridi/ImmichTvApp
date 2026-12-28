import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/design_system/foundations/zora_colors.dart';
import '../../../core/design_system/foundations/zora_layout.dart';
import '../../../core/design_system/foundations/zora_typography.dart';
import '../../../core/domain/entities/authenticated_session.dart';
import '../../../core/domain/entities/saved_profile.dart';
import '../../../core/domain/repositories/auth_repository.dart';
import '../../../core/tv/tv_traversal_policy.dart';
import '../../app_flow/presentation/view_models/app_flow_view_model.dart';
import 'view_models/profile_unlock_view_model.dart';
import 'widgets/pin_unlock_screen.dart';
import 'widgets/profile_tile.dart';

/// "Who's watching?": saved profiles in a centred row, then Add profile.
class ProfilePickerScreen extends StatelessWidget {
  const ProfilePickerScreen({super.key, required this.profiles});

  final List<SavedProfile> profiles;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) =>
          ProfileUnlockViewModel(context.read<AuthRepository>()),
      child: BlocListener<ProfileUnlockViewModel, ProfileUnlockState>(
        listener: _onUnlockChanged,
        child: Builder(builder: _buildBody),
      ),
    );
  }

  void _onUnlockChanged(BuildContext context, ProfileUnlockState state) {
    switch (state.status) {
      case ProfileUnlockStatus.unlocked:
        context.read<AppFlowViewModel>().completeSignIn(state.session!);
      case ProfileUnlockStatus.failed:
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(state.errorMessage!)));
      case ProfileUnlockStatus.idle || ProfileUnlockStatus.unlocking:
        break;
    }
  }

  Widget _buildBody(BuildContext context) {
    return Scaffold(
      backgroundColor: ZoraColors.canvas,
      body: Padding(
        padding: TvMetrics.safe,
        child: Column(
          children: [
            const Spacer(),
            const Text("Who's watching?", style: ZoraType.h1),
            const SizedBox(height: Space.s8),
            Text(
              'Choose a profile to open its library.',
              style: ZoraType.bodyLarge.copyWith(
                color: ZoraColors.textSecondary,
              ),
            ),
            const SizedBox(height: Space.s40),
            TvRegion(
              debugLabel: 'profiles',
              primary: true,
              child: LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
                  padding: const EdgeInsets.symmetric(vertical: Space.s12),
                  child: ConstrainedBox(
                    // Centred while the row fits; scrolls once it does not.
                    constraints: BoxConstraints(minWidth: constraints.maxWidth),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < profiles.length; i++) ...[
                          ProfileTile(
                            autofocus: i == 0,
                            avatar: ProfileAvatar(
                              initials: profiles[i].initials,
                              size: ProfileTile.avatarSize,
                            ),
                            title: profiles[i].name,
                            subtitle: profiles[i].email,
                            onPressed: () => _open(context, profiles[i]),
                          ),
                          const SizedBox(width: Space.s24),
                        ],
                        ProfileTile(
                          autofocus: profiles.isEmpty,
                          avatar: const ProfileAvatar(
                            icon: Icons.add_rounded,
                            size: ProfileTile.avatarSize,
                          ),
                          title: 'Add profile',
                          subtitle: 'New account',
                          onPressed: () =>
                              context.read<AppFlowViewModel>().showOnboarding(),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const Spacer(flex: 2),
          ],
        ),
      ),
    );
  }

  /// A profile with a PIN asks for it on its own screen, which returns the
  /// session; one without opens straight away.
  Future<void> _open(BuildContext context, SavedProfile profile) async {
    if (!profile.pinEnabled) {
      await context.read<ProfileUnlockViewModel>().unlock(profile.id);
      return;
    }
    final appFlow = context.read<AppFlowViewModel>();
    final session = await Navigator.of(context).push<AuthenticatedSession>(
      MaterialPageRoute(builder: (_) => PinUnlockScreen(profile: profile)),
    );
    if (session != null) await appFlow.completeSignIn(session);
  }
}
