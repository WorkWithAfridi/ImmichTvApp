import '../../../core/domain/repositories/screensaver_preferences.dart';
import '../../../platform/screensaver/system_screensaver_channel.dart';
import '../../screensaver/presentation/screensaver_host.dart';
import '../../screensaver/presentation/system_screensaver_app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/design_system/components/zora_buttons.dart';
import '../../../core/design_system/components/zora_dialog.dart';
import '../../../core/design_system/components/zora_list_row.dart';
import '../../../core/design_system/components/zora_status_view.dart';
import '../../../core/design_system/foundations/zora_colors.dart';
import '../../../core/design_system/foundations/zora_layout.dart';
import '../../../core/design_system/foundations/zora_typography.dart';
import '../../../core/domain/entities/authenticated_session.dart';
import '../../../core/domain/entities/server_capabilities.dart';
import '../../../core/tv/tv_traversal_policy.dart';
import '../../app_flow/presentation/view_models/app_flow_view_model.dart';
import '../../remote_pairing/domain/pairing_protocol.dart';
import '../../remote_pairing/domain/pairing_service.dart';
import '../../remote_pairing/presentation/phone_pairing_dialog.dart';
import '../../remote_pairing/presentation/tv_remote_actions.dart';
import 'view_models/settings_state.dart';
import 'view_models/settings_view_model.dart';
import 'widgets/pin_enrollment_dialog.dart';

/// Settings for the signed-in profile: account, PIN, phone remote, playback
/// and server details. One vertical list; up and down move row by row.
class SettingsSection extends StatefulWidget {
  const SettingsSection({super.key, required this.session});

  final AuthenticatedSession session;

  @override
  State<SettingsSection> createState() => _SettingsSectionState();
}

class _SettingsSectionState extends State<SettingsSection> {
  @override
  void initState() {
    super.initState();
    context.read<SettingsViewModel>().load();
  }

  Future<void> _togglePin(bool enable) async {
    final viewModel = context.read<SettingsViewModel>();
    if (!enable) {
      await viewModel.setPinEnabled(false);
      return;
    }
    await PinEnrollmentDialog.show(
      context,
      onSave: (pin) => viewModel.setPinEnabled(true, pin: pin),
    );
  }

  Future<void> _connectPhone() async {
    final service = maybeRemoteRepository<PhonePairingService>(context);
    if (service == null || !service.isSupported) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(
          content: Text('Phone remote is not available on this platform.'),
        ),
      );
      return;
    }
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          PhonePairingDialog(service: service, mode: PhonePairingMode.remote),
    );
  }

  Future<void> _signOut() async {
    final appFlow = context.read<AppFlowViewModel>();
    final confirmed = await showZoraDialog<bool>(
      context: context,
      builder: (context) => ZoraDialog(
        icon: Icons.logout_rounded,
        title: 'Sign out of this TV?',
        message:
            'The saved profile and its credentials are removed from this TV. '
            'Your photos stay on your Immich server.',
        actions: [
          ZoraButton(
            label: 'Cancel',
            autofocus: true,
            onPressed: () => Navigator.of(context).pop(false),
          ),
          ZoraButton(
            label: 'Sign out',
            icon: Icons.logout_rounded,
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );
    if (confirmed == true) await appFlow.signOut();
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<SettingsViewModel, SettingsState>(
      listenWhen: (a, b) =>
          a.message != b.message || a.errorMessage != b.errorMessage,
      listener: (context, state) {
        final text = state.errorMessage ?? state.message;
        final messenger = ScaffoldMessenger.maybeOf(context);
        if (text == null || messenger == null) return;
        messenger.showSnackBar(SnackBar(content: Text(text)));
        context.read<SettingsViewModel>().clearMessage();
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(
            height: TvMetrics.controlHeight + Space.s8,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text('Settings', style: ZoraType.h2),
            ),
          ),
          const SizedBox(height: Space.s16),
          Expanded(
            child: BlocBuilder<SettingsViewModel, SettingsState>(
              builder: (context, state) {
                if (!state.isLoaded) {
                  return ZoraStatusView(
                    kind: state.errorMessage == null
                        ? ZoraStatusKind.loading
                        : ZoraStatusKind.error,
                    title: state.errorMessage ?? 'Loading your settings…',
                  );
                }
                return _SettingsList(
                  session: widget.session,
                  state: state,
                  onTogglePin: _togglePin,
                  onConnectPhone: _connectPhone,
                  onSignOut: _signOut,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsList extends StatelessWidget {
  const _SettingsList({
    required this.session,
    required this.state,
    required this.onTogglePin,
    required this.onConnectPhone,
    required this.onSignOut,
  });

  final AuthenticatedSession session;
  final SettingsState state;
  final ValueChanged<bool> onTogglePin;
  final VoidCallback onConnectPhone;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final user = session.user;
    final name = user.name.trim().isEmpty ? user.email : user.name;
    final busy = state.isBusy;
    return TvRegion(
      debugLabel: 'settings',
      primary: true,
      child: Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.all(Space.s8),
            children: [
              const _GroupLabel('Account'),
              ZoraListRow(
                autofocus: true,
                leading: Icons.switch_account_outlined,
                title: 'Switch profile',
                subtitle: 'Signed in as $name · ${user.email}',
                onPressed: () =>
                    context.read<AppFlowViewModel>().showProfilePicker(),
              ),
              ZoraListRow(
                leading: Icons.logout_rounded,
                title: 'Sign out',
                subtitle: 'Remove this profile from the TV',
                onPressed: onSignOut,
              ),
              const _GroupLabel('Security'),
              ZoraSwitchRow(
                leading: Icons.lock_outline_rounded,
                title: 'Profile PIN',
                subtitle: state.pinEnabled
                    ? 'A PIN is required when switching to this profile.'
                    : 'No PIN required when switching to this profile.',
                value: state.pinEnabled,
                // Stays focusable while saving so focus is never dropped.
                onChanged: (value) {
                  if (!busy) onTogglePin(value);
                },
              ),
              const _GroupLabel('Phone remote'),
              _PhoneRemoteRows(onConnect: onConnectPhone),
              const _GroupLabel('Playback'),
              ZoraSwitchRow(
                leading: Icons.hd_outlined,
                title: 'Adaptive streaming (HLS)',
                subtitle:
                    'Smoother playback for supported videos. Falls back to '
                    'the original quality when unavailable.',
                value: state.hlsEnabled,
                onChanged: (value) {
                  if (!busy) {
                    context.read<SettingsViewModel>().setHlsEnabled(value);
                  }
                },
              ),
              const _GroupLabel('Screensaver'),
              _ScreensaverRows(
                profileId: state.profileId,
                pinEnabled: state.pinEnabled,
              ),
              const _GroupLabel('Server'),
              ZoraInfoRow(
                leading: Icons.dns_outlined,
                label: 'Immich version',
                value: session.capabilities.versionLabel,
              ),
              ZoraInfoRow(
                leading: Icons.extension_outlined,
                label: 'Available features',
                value: _featureSummary(session.capabilities),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PhoneRemoteRows extends StatelessWidget {
  const _PhoneRemoteRows({required this.onConnect});

  final VoidCallback onConnect;

  @override
  Widget build(BuildContext context) {
    final service = maybeRemoteRepository<PhonePairingService>(context);
    if (service == null) {
      return const ZoraInfoRow(
        leading: Icons.phone_android_rounded,
        label: 'Phone remote',
        value: 'Not available on this device',
      );
    }
    return StreamBuilder<PairingSnapshot?>(
      stream: service.updates,
      initialData: service.snapshot,
      builder: (context, snapshot) {
        final paired = snapshot.data?.phase == PairingPhase.active;
        return Column(
          children: [
            ZoraListRow(
              leading: Icons.phone_android_rounded,
              title: paired ? 'Add another phone' : 'Connect a phone',
              subtitle:
                  'Use a phone on the same Wi‑Fi as a remote. '
                  'Sign-in stays on this TV.',
              value: paired ? 'Connected' : 'Not connected',
              onPressed: onConnect,
            ),
            if (paired)
              ZoraListRow(
                leading: Icons.link_off_rounded,
                title: 'Disconnect',
                subtitle: 'Stop accepting commands from the phone',
                onPressed: service.stop,
              ),
          ],
        );
      },
    );
  }
}

/// Each row cycles through its choices on select, which needs no dialog and
/// works the same from a remote, a keyboard or a phone.
class _ScreensaverRows extends StatelessWidget {
  const _ScreensaverRows({required this.profileId, required this.pinEnabled});

  final String? profileId;
  final bool pinEnabled;

  @override
  Widget build(BuildContext context) {
    final preferences = context.read<ScreensaverPreferences>();
    return ValueListenableBuilder<ScreensaverSettings>(
      valueListenable: preferences.settings,
      builder: (context, settings, _) {
        final choices = ScreensaverSettings.idleChoices;
        final nextMinutes =
            choices[(choices.indexOf(settings.idleMinutes) + 1) %
                choices.length];
        final sources = ScreensaverSource.values;
        final nextSource =
            sources[(settings.source.index + 1) % sources.length];
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ZoraListRow(
              leading: Icons.timer_outlined,
              title: 'Start after',
              subtitle: 'Shows your photos when the TV has been idle',
              value: settings.enabled ? '${settings.idleMinutes} min' : 'Off',
              onPressed: () => preferences.update(
                settings.copyWith(idleMinutes: nextMinutes),
              ),
            ),
            ZoraListRow(
              leading: Icons.collections_outlined,
              title: 'Photos from',
              subtitle: 'Uses the whole library when this has no photos',
              value: settings.source.label,
              onPressed: () =>
                  preferences.update(settings.copyWith(source: nextSource)),
            ),
            ZoraListRow(
              leading: Icons.slideshow_outlined,
              title: 'Preview screensaver',
              subtitle: 'Press any key to come back',
              onPressed: () => ScreensaverHost.startNow(context),
            ),
            if (SystemScreensaverChannel.isSupported && profileId != null)
              _SystemScreensaverRow(
                settings: settings,
                profileId: profileId!,
                pinEnabled: pinEnabled,
              ),
          ],
        );
      },
    );
  }
}

/// Opts this profile in to the Android TV system screensaver, which runs
/// while the app is closed. A profile with a PIN can't be used, because
/// nobody unlocks the TV before it starts.
class _SystemScreensaverRow extends StatelessWidget {
  const _SystemScreensaverRow({
    required this.settings,
    required this.profileId,
    required this.pinEnabled,
  });

  final ScreensaverSettings settings;
  final String profileId;
  final bool pinEnabled;

  @override
  Widget build(BuildContext context) {
    final preferences = context.read<ScreensaverPreferences>();
    final on = !pinEnabled && settings.systemProfileId == profileId;
    return ZoraSwitchRow(
      leading: Icons.tv_outlined,
      title: 'Show when the app is closed',
      subtitle: pinEnabled
          ? 'Turn off the profile PIN first. Photos from a profile with a '
                'PIN never show while the app is closed.'
          : on
          ? 'Choose "Immich TV photos" as the screen saver in the TV '
                'settings.'
          : "Use this profile's photos as the TV's own screen saver.",
      value: on,
      onChanged: (value) async {
        if (pinEnabled) return;
        if (value) {
          await preferences.update(
            settings.copyWith(systemProfileId: profileId),
          );
          await SystemScreensaverChannel.openSystemSettings();
        } else {
          await preferences.update(settings.copyWith(clearSystemProfile: true));
          try {
            await systemScreensaverSessionStorage().clearSession();
          } catch (_) {}
        }
      },
    );
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Space.s16,
        Space.s24,
        Space.s16,
        Space.s8,
      ),
      child: Text(
        label.toUpperCase(),
        style: ZoraType.overline.copyWith(color: ZoraColors.textMuted),
      ),
    );
  }
}

String _featureSummary(ServerCapabilities capabilities) {
  final labels = <String>[
    if (capabilities.supports(ServerFeature.memories)) 'Memories',
    if (capabilities.supports(ServerFeature.smartSearch)) 'Smart search',
    if (capabilities.supports(ServerFeature.map)) 'Places',
    if (capabilities.supports(ServerFeature.hlsVideo)) 'Adaptive video',
  ];
  return labels.isEmpty ? 'Basic browsing' : labels.join(' · ');
}
