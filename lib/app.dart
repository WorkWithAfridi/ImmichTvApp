import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'src/app/app_shell.dart';
import 'src/core/design_system/theme/zora_theme.dart';
import 'src/core/config/app_environment.dart';
import 'src/core/network/immich_dio_factory.dart';
import 'src/core/performance/rebuild_metrics.dart';
import 'src/core/domain/repositories/asset_detail_repository.dart';
import 'src/core/domain/repositories/asset_image_repository.dart';
import 'src/core/domain/repositories/auth_repository.dart';
import 'src/core/domain/repositories/hls_session_repository.dart';
import 'src/core/domain/repositories/home_feed_repository.dart';
import 'src/core/domain/repositories/media_repository.dart';
import 'src/core/domain/repositories/search_repository.dart';
import 'src/core/domain/repositories/sso_repository.dart';
import 'src/core/domain/repositories/playback_preferences.dart';
import 'src/core/domain/repositories/screensaver_preferences.dart';
import 'src/core/domain/repositories/system_screensaver.dart';
import 'src/core/domain/repositories/voice_input.dart';
import 'src/core/domain/repositories/server_repository.dart';
import 'src/core/services/server_url_normalizer.dart';
import 'src/features/app_flow/presentation/view_models/app_flow_view_model.dart';
import 'src/features/app_flow/presentation/view_models/app_flow_state.dart';
import 'src/features/auth/data/immich_auth_repository.dart';
import 'src/features/auth/data/immich_sso_repository.dart';
import 'src/features/home/domain/home_settings.dart';
import 'src/features/onboarding/presentation/sso_sign_in_screen.dart';
import 'src/features/library/data/immich_asset_detail_repository.dart';
import 'src/features/library/data/immich_asset_image_repository.dart';
import 'src/features/library/data/immich_media_repository.dart';
import 'src/features/viewer/data/immich_hls_session_repository.dart';
import 'src/features/viewer/domain/hdr_playback_preference.dart';
import 'src/features/remote_pairing/data/phone_remote_session.dart';
import 'src/features/remote_pairing/domain/phone_remote.dart';
import 'src/features/mock/data/mock_asset_detail_repository.dart';
import 'src/features/mock/data/mock_auth_repository.dart';
import 'src/features/mock/data/mock_media_repository.dart';
import 'src/features/mock/data/mock_server_repository.dart';
import 'src/features/onboarding/data/immich_server_capabilities_repository.dart';
import 'src/features/onboarding/data/immich_server_repository.dart';
import 'src/features/remote_pairing/domain/pairing_service.dart';
import 'src/features/remote_pairing/data/pairing_service_factory.dart';
import 'src/features/remote_pairing/presentation/remote_command_controller.dart';
import 'src/features/remote_pairing/presentation/tv_remote_actions.dart';
import 'src/platform/storage/platform_home_preferences.dart';
import 'src/platform/storage/platform_playback_preferences.dart';
import 'src/platform/storage/platform_profile_storage.dart';
import 'src/platform/storage/platform_screensaver_preferences.dart';
import 'src/platform/screensaver/system_screensaver_channel.dart';
import 'src/platform/storage/platform_hdr_playback_preference.dart';
import 'src/platform/voice/platform_voice_input.dart';
import 'src/core/design_system/components/performance_overlay.dart';
import 'src/core/tv/tv_canvas.dart';
import 'src/core/tv/tv_focus_debug.dart';
import 'src/core/tv/tv_key_map.dart';
import 'src/features/remote_pairing/presentation/phone_form_factor.dart';

void runImmichTvApp() {
  runApp(ImmichTvApp());
}

class ImmichTvApp extends StatelessWidget {
  ImmichTvApp({
    super.key,
    AuthRepository? authRepository,
    AssetImageRepository? assetImageRepository,
    ServerRepository? serverRepository,
    MediaRepository? mediaRepository,
    SearchRepository? searchRepository,
    SsoRepository? ssoRepository,
    AssetDetailRepository? assetDetailRepository,
    PlaybackPreferences? playbackPreferences,
    ScreensaverPreferences? screensaverPreferences,
    HomePreferences? homePreferences,
    VoiceInput? voiceInput,
    SystemScreensaver? systemScreensaver,
    HdrPlaybackPreference? hdrPlaybackPreference,
    PhoneRemoteFactory? phoneRemoteFactory,
    HlsSessionRepository? hlsSessionRepository,
    PhonePairingService? phonePairingService,
    RemoteActionHandler? remoteActionHandler,
    bool? useMockServices,
  }) : _environment = AppEnvironment(useMockServices: useMockServices ?? false),
       _playbackPreferences =
           playbackPreferences ?? PlatformPlaybackPreferences.shared,
       _screensaverPreferences =
           screensaverPreferences ?? PlatformScreensaverPreferences.shared,
       _homePreferences = homePreferences ?? const PlatformHomePreferences(),
       _voiceInput = voiceInput ?? const PlatformVoiceInput(),
       _systemScreensaver =
           systemScreensaver ?? const PlatformSystemScreensaver(),
       _hdrPlaybackPreference =
           hdrPlaybackPreference ?? const PlatformHdrPlaybackPreference(),
       _phoneRemoteFactory = phoneRemoteFactory ?? PhoneRemoteSession.new,
       _hlsSessionRepository =
           hlsSessionRepository ??
           ImmichHlsSessionRepository(dio: ImmichDioFactory.create()),
       _authRepository =
           authRepository ??
           ((useMockServices ?? false)
               ? MockAuthRepository(profileStorage: PlatformProfileStorage())
               : ImmichAuthRepository(
                   dio: ImmichDioFactory.create(),
                   profileStorage: PlatformProfileStorage(),
                   capabilitiesRepository: ImmichServerCapabilitiesRepository(
                     dio: ImmichDioFactory.create(),
                   ),
                 )),
       _serverRepository =
           serverRepository ??
           ((useMockServices ?? false)
               ? MockServerRepository(normalizer: const ServerUrlNormalizer())
               : ImmichServerRepository(
                   dio: ImmichDioFactory.create(),
                   normalizer: const ServerUrlNormalizer(),
                 )),
       _assetDetailRepository =
           assetDetailRepository ??
           ((useMockServices ?? false)
               ? const MockAssetDetailRepository()
               : ImmichAssetDetailRepository(dio: ImmichDioFactory.create())),
       _assetImageRepository =
           assetImageRepository ?? ImmichAssetImageRepository(),
       _phonePairingService =
           phonePairingService ?? createPhonePairingService(),
       _remoteActionHandler = remoteActionHandler,
       _mediaRepository =
           mediaRepository ??
           ((useMockServices ?? false)
               ? MockMediaRepository()
               : ImmichMediaRepository(
                   dio: ImmichDioFactory.create(),
                   playbackPreferences:
                       playbackPreferences ??
                       PlatformPlaybackPreferences.shared,
                 )) {
    _ssoRepository =
        ssoRepository ??
        // SSO signs in through the real auth repository, so an injected
        // (fake) one gets no SSO unless a test injects that too.
        ((useMockServices ?? false) ||
                authRepository != null ||
                !SsoSignInScreen.isSupported
            ? const UnavailableSsoRepository()
            : ImmichSsoRepository(
                dio: ImmichDioFactory.create(),
                authRepository: _authRepository,
              ));
    _searchRepository =
        searchRepository ??
        switch (_mediaRepository) {
          final SearchRepository search => search,
          _ => const UnavailableSearchRepository(),
        };
    unawaited(_playbackPreferences.load());
    unawaited(_screensaverPreferences.load());
  }

  final AppEnvironment _environment;
  final PlaybackPreferences _playbackPreferences;
  final ScreensaverPreferences _screensaverPreferences;
  final HomePreferences _homePreferences;
  final VoiceInput _voiceInput;
  final SystemScreensaver _systemScreensaver;
  final HdrPlaybackPreference _hdrPlaybackPreference;
  final PhoneRemoteFactory _phoneRemoteFactory;
  final HlsSessionRepository _hlsSessionRepository;
  late final AuthRepository _authRepository;
  late final AssetDetailRepository _assetDetailRepository;
  late final AssetImageRepository _assetImageRepository;
  late final ServerRepository _serverRepository;
  late final MediaRepository _mediaRepository;
  late final SearchRepository _searchRepository;
  late final SsoRepository _ssoRepository;
  final PhonePairingService _phonePairingService;
  final RemoteActionHandler? _remoteActionHandler;

  @override
  Widget build(BuildContext context) {
    final appRepositories = <RepositoryProvider>[
      RepositoryProvider<AppEnvironment>.value(value: _environment),
      RepositoryProvider<AuthRepository>.value(value: _authRepository),
      RepositoryProvider<AssetImageRepository>.value(
        value: _assetImageRepository,
      ),
      RepositoryProvider<AssetDetailRepository>.value(
        value: _assetDetailRepository,
      ),
      RepositoryProvider<ServerRepository>.value(value: _serverRepository),
      RepositoryProvider<MediaRepository>.value(value: _mediaRepository),
      RepositoryProvider<SearchRepository>.value(value: _searchRepository),
      RepositoryProvider<SsoRepository>.value(value: _ssoRepository),
      RepositoryProvider<PlaybackPreferences>.value(
        value: _playbackPreferences,
      ),
      RepositoryProvider<ScreensaverPreferences>.value(
        value: _screensaverPreferences,
      ),
      RepositoryProvider<HomeFeedRepository>.value(
        value: switch (_mediaRepository) {
          final HomeFeedRepository feed => feed,
          _ => const UnavailableHomeFeedRepository(),
        },
      ),
      RepositoryProvider<HomePreferences>.value(value: _homePreferences),
      RepositoryProvider<VoiceInput>.value(value: _voiceInput),
      RepositoryProvider<SystemScreensaver>.value(value: _systemScreensaver),
      RepositoryProvider<HdrPlaybackPreference>.value(
        value: _hdrPlaybackPreference,
      ),
      RepositoryProvider<PhoneRemoteFactory>.value(value: _phoneRemoteFactory),
      RepositoryProvider<HlsSessionRepository>.value(
        value: _hlsSessionRepository,
      ),
    ];

    return MultiRepositoryProvider(
      providers: appRepositories,
      child: MaterialApp(
        title: 'Immich TV',
        debugShowCheckedModeBanner: false,
        theme: ZoraTheme.dark(),
        themeMode: ThemeMode.dark,
        builder: (context, child) => _TvRoot(child: child!),
        home: RebuildMetrics.isEnabled
            ? ImmichPerformanceOverlay(
                child: _AdaptiveAppEntry(
                  authRepository: _authRepository,
                  phonePairingService: _phonePairingService,
                  remoteActionHandler: _remoteActionHandler,
                ),
              )
            : _AdaptiveAppEntry(
                authRepository: _authRepository,
                phonePairingService: _phonePairingService,
                remoteActionHandler: _remoteActionHandler,
              ),
      ),
    );
  }
}

/// Installs the remote key map above the navigator so routes and dialogs share
/// it, and lays every non-phone window out on the TV canvas (`TvMetrics.canvasWidth`). Compact
/// phones keep their native size; their shell scales only the library.
class _TvRoot extends StatelessWidget {
  const _TvRoot({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isPhone = isPhoneFormFactor(
      MediaQuery.sizeOf(context),
      platform: Theme.of(context).platform,
    );
    final content = TvKeyMap(child: TvFocusDebug(child: child));
    return isPhone ? content : TvCanvas(child: content);
  }
}

class _AdaptiveAppEntry extends StatelessWidget {
  const _AdaptiveAppEntry({
    required this.authRepository,
    required this.phonePairingService,
    this.remoteActionHandler,
  });

  final AuthRepository authRepository;
  final PhonePairingService phonePairingService;
  final RemoteActionHandler? remoteActionHandler;

  @override
  Widget build(BuildContext context) {
    return _AdaptiveViewportGate(
      authRepository: authRepository,
      phonePairingService: phonePairingService,
      remoteActionHandler: remoteActionHandler,
    );
  }
}

class _AdaptiveViewportGate extends StatefulWidget {
  const _AdaptiveViewportGate({
    required this.authRepository,
    required this.phonePairingService,
    this.remoteActionHandler,
  });

  final AuthRepository authRepository;
  final PhonePairingService phonePairingService;
  final RemoteActionHandler? remoteActionHandler;

  @override
  State<_AdaptiveViewportGate> createState() => _AdaptiveViewportGateState();
}

class _AdaptiveViewportGateState extends State<_AdaptiveViewportGate>
    with WidgetsBindingObserver {
  late final RemotePlaybackRegistry _playbackRegistry;
  late final RemoteCommandController _remoteController;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _playbackRegistry = RemotePlaybackRegistry();
    _remoteController = RemoteCommandController(
      service: widget.phonePairingService,
      actions:
          widget.remoteActionHandler ??
          FocusRemoteActionHandler(_playbackRegistry),
    )..start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _remoteController.dispose();
    widget.phonePairingService.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        _remoteController.setAppActive(true);
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
        _remoteController.setAppActive(false);
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        _remoteController.setAppActive(false);
        unawaited(widget.phonePairingService.stop());
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => AppFlowViewModel(widget.authRepository)..initialize(),
      child: BlocListener<AppFlowViewModel, AppFlowState>(
        listener: (context, state) {
          _remoteController.setSurface(switch (state.stage) {
            AppStage.bootstrap => RemoteAppSurface.bootstrap,
            AppStage.onboarding => RemoteAppSurface.onboarding,
            AppStage.profilePicker => RemoteAppSurface.home,
            AppStage.home => RemoteAppSurface.home,
          });
        },
        child: MultiRepositoryProvider(
          providers: [
            RepositoryProvider<PhonePairingService>.value(
              value: widget.phonePairingService,
            ),
            RepositoryProvider<RemoteCommandController>.value(
              value: _remoteController,
            ),
            RepositoryProvider<RemotePlaybackRegistry>.value(
              value: _playbackRegistry,
            ),
          ],
          child: const AppShell(),
        ),
      ),
    );
  }
}
