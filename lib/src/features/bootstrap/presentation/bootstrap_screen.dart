import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../core/design_system/components/immich_logo.dart';
import '../../../core/design_system/foundations/zora_colors.dart';
import '../../../core/design_system/foundations/zora_layout.dart';
import '../../../core/design_system/foundations/zora_typography.dart';

/// The cold-start splash shown while saved profiles load.
class BootstrapFlow extends StatefulWidget {
  const BootstrapFlow({super.key});

  @override
  State<BootstrapFlow> createState() => _BootstrapFlowState();
}

class _BootstrapFlowState extends State<BootstrapFlow> {
  // Created once: a FutureBuilder future made in build() would restart on
  // every rebuild.
  late final Future<PackageInfo> _packageInfo = PackageInfo.fromPlatform();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ZoraColors.canvas,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ImmichLogo(size: 120),
            const SizedBox(height: Space.s24),
            const Text('Immich TV', style: ZoraType.h1),
            const SizedBox(height: Space.s8),
            FutureBuilder<PackageInfo>(
              future: _packageInfo,
              builder: (context, snapshot) {
                final info = snapshot.data;
                return AnimatedOpacity(
                  opacity: info == null ? 0 : 1,
                  duration: ZoraMotion.of(context, ZoraMotion.state),
                  curve: ZoraMotion.enter,
                  child: Text(
                    info == null
                        ? ' '
                        : 'Version ${info.version} (${info.buildNumber})',
                    style: ZoraType.label.copyWith(
                      color: ZoraColors.textMuted,
                      fontFeatures: ZoraType.figures,
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
