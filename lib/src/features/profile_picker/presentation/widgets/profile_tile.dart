import 'package:flutter/material.dart';

import '../../../../core/design_system/components/zora_focus_frame.dart';
import '../../../../core/design_system/foundations/zora_colors.dart';
import '../../../../core/design_system/foundations/zora_layout.dart';
import '../../../../core/design_system/foundations/zora_typography.dart';
import '../../../../core/tv/tv_focusable.dart';

/// Grayscale circle with a profile's initials or a glyph.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({super.key, this.initials, this.icon, this.size = 96});

  final String? initials;
  final IconData? icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: icon == null ? ZoraColors.surfaceStrong : ZoraColors.surface,
        border: Border.all(color: ZoraColors.borderSubtle),
      ),
      child: icon != null
          ? Icon(icon, size: size * 0.4, color: ZoraColors.text)
          : Text(
              initials ?? '',
              style: ZoraType.h1.copyWith(fontSize: size * 0.34),
            ),
    );
  }
}

/// One choice on the profile picker: avatar, name and a secondary line.
class ProfileTile extends StatelessWidget {
  const ProfileTile({
    super.key,
    required this.avatar,
    required this.title,
    required this.subtitle,
    required this.onPressed,
    this.autofocus = false,
  });

  static const width = 176.0;
  static const avatarSize = 96.0;

  final Widget avatar;
  final String title;
  final String subtitle;
  final VoidCallback onPressed;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: TvFocusable(
        autofocus: autofocus,
        onPressed: onPressed,
        builder: (context, state) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ZoraFocusFrame(
                focused: state.isFocused,
                radius: avatarSize / 2,
                child: avatar,
              ),
              const SizedBox(height: Space.s16),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: ZoraType.h3.copyWith(
                  color: state.isFocused
                      ? ZoraColors.text
                      : ZoraColors.textSecondary,
                ),
              ),
              const SizedBox(height: Space.s4),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: ZoraType.secondary.copyWith(color: ZoraColors.textMuted),
              ),
            ],
          );
        },
      ),
    );
  }
}
