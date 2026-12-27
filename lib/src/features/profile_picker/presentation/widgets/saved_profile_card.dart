import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../../core/domain/entities/authenticated_session.dart';
import '../../../../core/domain/entities/saved_profile.dart';
import '../../../../core/domain/repositories/auth_repository.dart';
import '../../../../core/design_system/foundations/app_focus_decoration.dart';
import '../../../../core/design_system/foundations/app_scale.dart';
import '../../../../core/tv/tv_focusable.dart';
import '../../../app_flow/presentation/view_models/app_flow_view_model.dart';
import 'pin_unlock_screen.dart';
import 'profile_avatar_color.dart';
import '../../../../core/design_system/foundations/zora_colors.dart';
import '../../../../core/design_system/foundations/zora_layout.dart';

class SavedProfileCard extends StatelessWidget {
  const SavedProfileCard({
    super.key,
    required this.profile,
    required this.autofocus,
    required this.isTvLayout,
  });

  final SavedProfile profile;
  final bool autofocus;
  final bool isTvLayout;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scale = AppScale.of(context);
    final avatarColor = profileAvatarColor(profile);

    return TvFocusable(
      autofocus: autofocus,
      onPressed: () async {
        AuthenticatedSession? session;
        if (profile.pinEnabled) {
          session = await Navigator.of(context).push<AuthenticatedSession>(
            MaterialPageRoute(
              builder: (_) => PinUnlockScreen(profile: profile),
            ),
          );
        } else {
          try {
            session = await context
                .read<AuthRepository>()
                .signInWithSavedProfile(profileId: profile.id);
          } catch (error) {
            if (!context.mounted) {
              return;
            }
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  error is AppException
                      ? error.message
                      : 'We could not open this profile right now.',
                ),
              ),
            );
            return;
          }
        }

        if (!context.mounted || session == null) {
          return;
        }

        await context.read<AppFlowViewModel>().completeSignIn(session);
      },
      builder: (context, focusState) {
        final isFocused = focusState.isFocused;
        final isActive = focusState.isActive;

        return AnimatedScale(
          duration: ZoraMotion.state,
          scale: isActive ? 1.02 : 1,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: scale.space(isTvLayout ? 12 : 8, min: 8, max: 12),
              vertical: scale.space(isTvLayout ? 10 : 8, min: 8, max: 10),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Center(
                  child: AnimatedContainer(
                    duration: ZoraMotion.state,
                    padding: EdgeInsets.all(
                      scale.space(isTvLayout ? 6 : 4, min: 4, max: 6),
                    ),
                    decoration: AppFocusDecoration.circle(
                      isFocused: isFocused,
                      isActive: isActive,
                      backgroundColor: ZoraColors.transparent,
                    ),
                    child: CircleAvatar(
                      radius: scale.sizeOf(
                        isTvLayout ? 52 : 42,
                        min: 40,
                        max: 50,
                      ),
                      backgroundColor: avatarColor,
                      foregroundColor: ZoraColors.text,
                      child: Text(
                        profile.initials,
                        style:
                            (isTvLayout
                                    ? theme.textTheme.headlineMedium
                                    : theme.textTheme.headlineSmall)
                                ?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  fontSize: scale.text(
                                    isTvLayout ? 30 : 24,
                                    min: 22,
                                    max: 28,
                                  ),
                                ),
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  height: scale.space(isTvLayout ? 18 : 14, min: 12, max: 18),
                ),
                Text(
                  profile.name,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style:
                      (isTvLayout
                              ? theme.textTheme.headlineSmall
                              : theme.textTheme.titleLarge)
                          ?.copyWith(
                            fontWeight: FontWeight.w800,
                            fontSize: scale.text(
                              isTvLayout ? 26 : 22,
                              min: 18,
                              max: 24,
                            ),
                          ),
                ),
                SizedBox(height: scale.space(Space.s8, min: 8, max: 8)),
                Text(
                  profile.email,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style:
                      (isTvLayout
                              ? theme.textTheme.titleSmall
                              : theme.textTheme.bodySmall)
                          ?.copyWith(
                            color: ZoraColors.textSecondary,
                            height: 1.4,
                            fontSize: scale.text(
                              isTvLayout ? 15 : 13,
                              min: 12,
                              max: 15,
                            ),
                          ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
