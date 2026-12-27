import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_spacing.dart';
import 'phone_form_factor.dart';
import 'phone_remote_screen.dart';

enum _PhoneExperience { library, remote }

/// Adds a compact phone-only switch between the Immich library and TV remote.
/// Larger Android layouts and all non-mobile targets retain the regular shell.
class MobileExperienceShell extends StatefulWidget {
  const MobileExperienceShell({super.key, required this.tvExperience});

  /// The normal app shell for the current app stage. Keeping this independent
  /// of authentication lets a phone open the remote before signing in.
  final Widget tvExperience;

  @override
  State<MobileExperienceShell> createState() => _MobileExperienceShellState();
}

class _MobileExperienceShellState extends State<MobileExperienceShell> {
  _PhoneExperience _experience = _PhoneExperience.library;

  @override
  Widget build(BuildContext context) {
    final isPhone = isPhoneFormFactor(
      MediaQuery.sizeOf(context),
      platform: defaultTargetPlatform,
      isWeb: kIsWeb,
    );
    if (!isPhone) return widget.tvExperience;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                AppSpacing.xs,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _experience == _PhoneExperience.remote
                          ? 'TV Remote'
                          : 'Immich TV',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  SegmentedButton<_PhoneExperience>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: _PhoneExperience.library,
                        icon: Icon(Icons.photo_library_outlined),
                        label: Text('TV'),
                      ),
                      ButtonSegment(
                        value: _PhoneExperience.remote,
                        icon: Icon(Icons.gamepad_outlined),
                        label: Text('Remote'),
                      ),
                    ],
                    selected: {_experience},
                    onSelectionChanged: (selection) {
                      setState(() => _experience = selection.first);
                    },
                  ),
                ],
              ),
            ),
            Expanded(
              child: switch (_experience) {
                _PhoneExperience.library => widget.tvExperience,
                _PhoneExperience.remote => const PhoneRemoteScreen(),
              },
            ),
          ],
        ),
      ),
    );
  }
}
