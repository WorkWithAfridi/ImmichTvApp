import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/design_system/components/zora_status_view.dart';
import '../../../core/design_system/foundations/zora_colors.dart';
import '../../../core/design_system/foundations/zora_layout.dart';
import '../../../core/design_system/foundations/zora_typography.dart';
import '../../../core/tv/tv_canvas.dart';
import 'phone_form_factor.dart';
import 'phone_remote_screen.dart';

enum _PhoneExperience { library, remote }

/// Adds a compact phone-only switch between the Immich library and TV remote.
/// TVs, tablets, desktop and web get the TV experience unchanged.
///
/// On a phone the library is the TV layout scaled onto the screen, so it is
/// only offered in landscape; portrait shows a hint and the Remote.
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

  void _select(_PhoneExperience experience) {
    setState(() => _experience = experience);
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isPhone = isPhoneFormFactor(
      size,
      platform: defaultTargetPlatform,
      isWeb: kIsWeb,
    );
    if (!isPhone) return widget.tvExperience;
    final landscape = size.width > size.height;

    return Scaffold(
      backgroundColor: ZoraColors.canvas,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Space.s16,
                Space.s12,
                Space.s16,
                Space.s8,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _experience == _PhoneExperience.remote
                          ? 'TV Remote'
                          : 'Immich TV',
                      style: ZoraType.h3,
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
                    onSelectionChanged: (selection) => _select(selection.first),
                  ),
                ],
              ),
            ),
            Expanded(
              child: switch (_experience) {
                _PhoneExperience.remote => const PhoneRemoteScreen(),
                _PhoneExperience.library when landscape => TvCanvas(
                  child: widget.tvExperience,
                ),
                _PhoneExperience.library => _RotateHint(
                  onUseRemote: () => _select(_PhoneExperience.remote),
                ),
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _RotateHint extends StatelessWidget {
  const _RotateHint({required this.onUseRemote});

  final VoidCallback onUseRemote;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(Space.s24),
      child: ZoraStatusView(
        kind: ZoraStatusKind.info,
        icon: Icons.screen_rotation_outlined,
        title: 'Turn your phone sideways',
        message:
            'The library uses the TV layout. Rotate to landscape to browse, '
            'or use this phone as the TV remote.',
        actionLabel: 'Use as remote',
        onAction: onUseRemote,
      ),
    );
  }
}
