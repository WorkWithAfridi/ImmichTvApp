import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/design_system/components/immich_logo.dart';
import '../../../core/design_system/components/zora_nav_rail.dart';
import '../../../core/design_system/foundations/zora_colors.dart';
import '../../../core/design_system/foundations/zora_layout.dart';
import '../../../core/domain/entities/authenticated_session.dart';
import '../../../core/domain/repositories/auth_repository.dart';
import '../../../core/domain/repositories/home_feed_repository.dart';
import '../../../core/domain/repositories/media_repository.dart';
import '../../../core/domain/repositories/playback_preferences.dart';
import '../../../core/domain/repositories/search_repository.dart';
import '../../../core/domain/repositories/screensaver_preferences.dart';
import '../../../core/domain/repositories/system_screensaver.dart';
import '../../../core/domain/repositories/voice_input.dart';
import '../../../core/tv/tv_traversal_policy.dart';
import '../../library/presentation/sections/collections_sections.dart';
import '../../library/presentation/sections/favorites_section.dart';
import '../../library/presentation/sections/timeline_section.dart';
import '../../library/presentation/view_models/library_state.dart';
import '../../library/presentation/view_models/library_view_model.dart';
import '../../screensaver/presentation/screensaver_host.dart';
import '../../search/presentation/search_section.dart';
import '../../search/presentation/view_models/search_view_model.dart';
import '../../settings/presentation/settings_section.dart';
import '../../settings/presentation/view_models/settings_view_model.dart';
import '../domain/home_settings.dart';
import 'for_you_section.dart';
import 'view_models/for_you_state.dart';
import 'view_models/for_you_view_model.dart';
import 'widgets/connectivity_banner.dart';
import 'widgets/home_dialogs.dart';

/// The signed-in TV shell: a navigation rail and one library section.
///
/// Back walks outward and never traps: content → rail → Home → exit.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.session});

  final AuthenticatedSession session;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (context) =>
              LibraryViewModel(context.read<MediaRepository>(), session)
                ..loadInitial(),
        ),
        // Lives with Home so returning to it shows the same choices at once.
        BlocProvider(
          create: (context) {
            final library = context.read<LibraryViewModel>();
            return ForYouViewModel(
              feed: context.read<HomeFeedRepository>(),
              media: context.read<MediaRepository>(),
              preferences: context.read<HomePreferences>(),
              session: session,
              library: library.state,
              libraryChanges: library.stream,
            )..start();
          },
        ),
        // Lives with Home so a query and its results survive tab switches.
        BlocProvider(
          create: (context) => SearchViewModel(
            context.read<SearchRepository>(),
            session,
            voiceInput: context.read<VoiceInput>(),
          ),
        ),
      ],
      child: ScreensaverHost(
        session: session,
        child: _HomeShell(session: session),
      ),
    );
  }
}

/// Rail order: Search on top, as on the platform TV apps; Settings at the
/// bottom.
const _tabs = <LibraryTab>[
  LibraryTab.search,
  LibraryTab.home,
  LibraryTab.timeline,
  LibraryTab.favorites,
  LibraryTab.albums,
  LibraryTab.people,
  LibraryTab.places,
  LibraryTab.memories,
  LibraryTab.settings,
];

const _destinations = <ZoraNavDestination>[
  ZoraNavDestination(
    icon: Icons.search_rounded,
    selectedIcon: Icons.search_rounded,
    label: 'Search',
  ),
  ZoraNavDestination(
    icon: Icons.home_outlined,
    selectedIcon: Icons.home_rounded,
    label: 'Home',
  ),
  ZoraNavDestination(
    icon: Icons.photo_library_outlined,
    selectedIcon: Icons.photo_library_rounded,
    label: 'Timeline',
  ),
  ZoraNavDestination(
    icon: Icons.favorite_border_rounded,
    selectedIcon: Icons.favorite_rounded,
    label: 'Favorites',
  ),
  ZoraNavDestination(
    icon: Icons.photo_album_outlined,
    selectedIcon: Icons.photo_album_rounded,
    label: 'Albums',
  ),
  ZoraNavDestination(
    icon: Icons.people_outline_rounded,
    selectedIcon: Icons.people_rounded,
    label: 'People',
  ),
  ZoraNavDestination(
    icon: Icons.place_outlined,
    selectedIcon: Icons.place_rounded,
    label: 'Places',
  ),
  ZoraNavDestination(
    icon: Icons.auto_awesome_outlined,
    selectedIcon: Icons.auto_awesome_rounded,
    label: 'Memories',
  ),
  ZoraNavDestination(
    icon: Icons.settings_outlined,
    selectedIcon: Icons.settings_rounded,
    label: 'Settings',
  ),
];

class _HomeShell extends StatefulWidget {
  const _HomeShell({required this.session});

  final AuthenticatedSession session;

  @override
  State<_HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<_HomeShell> {
  final _railNodes = [
    for (final tab in _tabs) FocusNode(debugLabel: 'rail-${tab.name}'),
  ];
  final _content = GlobalKey<TvRegionState>();
  final _voiceRequests = VoiceSearchRequests();

  @override
  void initState() {
    super.initState();
    _focusContentSoon();
  }

  @override
  void dispose() {
    for (final node in _railNodes) {
      node.dispose();
    }
    _voiceRequests.dispose();
    super.dispose();
  }

  LibraryViewModel get _viewModel => context.read<LibraryViewModel>();

  ForYouViewModel get _forYou => context.read<ForYouViewModel>();

  void _retry() {
    _viewModel.retry();
    _forYou.reload();
  }

  void _open(int index) {
    _viewModel.selectTab(_tabs[index]);
    _focusContentSoon();
  }

  /// Moves focus into the section once it has something focusable. Sections
  /// load asynchronously (a library page, the settings store), so this waits
  /// while the library is loading and retries for a moment after; it gives
  /// up if the user moves focus elsewhere first, and falls back to the rail
  /// when the section stays empty.
  void _focusContentSoon() {
    final origin = FocusManager.instance.primaryFocus;
    var frames = 0;
    void attempt() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final focus = FocusManager.instance.primaryFocus;
        if (focus != origin && _contentHasFocus) return;
        if (focus != origin && _railHasFocus) return;
        final onHome = _viewModel.state.selectedTab == LibraryTab.home;
        final isLoading = onHome
            ? _forYou.state.status == ForYouStatus.loading
            : _viewModel.state.status == LibraryLoadStatus.loading;
        // Home opens on today's memories before the rest has loaded.
        if ((onHome || !isLoading) &&
            _content.currentState?.focusRememberedOrFirst() == true) {
          return;
        }
        if (isLoading) {
          attempt(); // The next state change brings a frame.
          return;
        }
        // Counted in frames rather than wall time so tests on a fake clock
        // see the same patience as a TV.
        if (++frames < _contentFocusPatienceFrames) {
          attempt();
          WidgetsBinding.instance.scheduleFrame();
          return;
        }
        if (!_railHasFocus) _focusRail();
      });
    }

    attempt();
  }

  /// About a second and a half at 60 fps.
  static const _contentFocusPatienceFrames = 90;

  bool get _contentHasFocus => _content.currentState?.node.hasFocus ?? false;

  void _focusRail() {
    _railNodes[_tabs.indexOf(_viewModel.state.selectedTab)].requestFocus();
  }

  bool get _railHasFocus => _railNodes.any((node) => node.hasFocus);

  void _onBack() {
    if (!_railHasFocus) {
      _focusRail();
      return;
    }
    if (_viewModel.state.selectedTab != LibraryTab.home) {
      _viewModel.selectTab(LibraryTab.home);
      _railNodes[_tabs.indexOf(LibraryTab.home)].requestFocus();
      return;
    }
    SystemNavigator.pop();
  }

  /// The remote's Search key opens Search and starts listening. When focus
  /// is already inside Search, the section handles the key itself.
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (!isVoiceSearchKey(event.logicalKey)) return KeyEventResult.ignored;
    if (event is KeyDownEvent) {
      _voiceRequests.request();
      if (_viewModel.state.selectedTab != LibraryTab.search) {
        _open(_tabs.indexOf(LibraryTab.search));
      }
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: _onKey,
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _onBack();
        },
        child: Scaffold(
          backgroundColor: ZoraColors.canvas,
          body: Stack(
            fit: StackFit.expand,
            children: [
              Positioned.fill(
                left: ZoraNavRail.collapsedWidth + Space.s8,
                right: TvMetrics.contentRight,
                top: TvMetrics.safeVertical,
                // Lists scroll to the screen edge and pad their own end.
                bottom: 0,
                child: TvRegion(
                  key: _content,
                  debugLabel: 'content',
                  child: BlocBuilder<LibraryViewModel, LibraryState>(
                    buildWhen: (a, b) => a.selectedTab != b.selectedTab,
                    builder: (context, state) => KeyedSubtree(
                      key: ValueKey(state.selectedTab),
                      child: _section(state.selectedTab),
                    ),
                  ),
                ),
              ),
              BlocBuilder<LibraryViewModel, LibraryState>(
                buildWhen: (a, b) =>
                    a.isOffline != b.isOffline ||
                    a.lastUpdatedAt != b.lastUpdatedAt,
                builder: (context, state) => !state.isOffline
                    ? const SizedBox.shrink()
                    : Positioned(
                        right: TvMetrics.safeHorizontal,
                        bottom: TvMetrics.safeVertical,
                        child: ConnectivityBanner(
                          lastUpdatedAt: state.lastUpdatedAt,
                          onRetry: _retry,
                        ),
                      ),
              ),
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                child: BlocBuilder<LibraryViewModel, LibraryState>(
                  buildWhen: (a, b) => a.selectedTab != b.selectedTab,
                  builder: (context, state) => ZoraNavRail(
                    destinations: _destinations,
                    focusNodes: _railNodes,
                    selectedIndex: _tabs.indexOf(state.selectedTab),
                    onSelected: _open,
                    footerCount: 1,
                    header: const ImmichLogo(size: 32),
                    headerLabel: 'Immich TV',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _section(LibraryTab tab) {
    final session = widget.session;
    return switch (tab) {
      LibraryTab.home => ForYouSection(
        session: session,
        onSeeAll: (tab) => _open(_tabs.indexOf(tab)),
        onRetry: _retry,
      ),
      LibraryTab.search => SearchSection(
        session: session,
        voiceRequests: _voiceRequests,
      ),
      LibraryTab.timeline => TimelineSection(session: session),
      LibraryTab.favorites => FavoritesSection(session: session),
      LibraryTab.albums => AlbumsSection(session: session),
      LibraryTab.people => PeopleSection(session: session),
      LibraryTab.places => PlacesSection(session: session),
      LibraryTab.memories => MemoriesSection(session: session),
      LibraryTab.settings => BlocProvider(
        create: (context) => SettingsViewModel(
          authRepository: context.read<AuthRepository>(),
          session: session,
          playbackPreferences: context.read<PlaybackPreferences>(),
          screensaverPreferences: context.read<ScreensaverPreferences>(),
          systemScreensaver: context.read<SystemScreensaver>(),
        ),
        child: SettingsSection(
          session: session,
          onCustomizeHome: () => showCustomizeHomeDialog(context, _forYou),
        ),
      ),
    };
  }
}
