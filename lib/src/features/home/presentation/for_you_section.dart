import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/design_system/components/loading_skeleton.dart';
import '../../../core/design_system/components/zora_buttons.dart';
import '../../../core/design_system/components/zora_status_view.dart';
import '../../../core/design_system/foundations/zora_layout.dart';
import '../../../core/domain/entities/authenticated_session.dart';
import '../../../core/tv/tv_traversal_policy.dart';
import '../../library/domain/asset_collection_source.dart';
import '../../library/domain/asset_grouping.dart';
import '../../library/presentation/collection/asset_collection_screen.dart';
import '../../library/presentation/sections/collections_sections.dart';
import '../../library/presentation/view_models/library_state.dart';
import '../../library/presentation/widgets/asset_tile.dart';
import '../../library/presentation/widgets/collection_card.dart';
import '../../library/presentation/widgets/library_section.dart';
import '../../library/presentation/widgets/open_asset_viewer.dart';
import '../domain/home_feed.dart';
import '../domain/home_settings.dart';
import 'view_models/for_you_state.dart';
import 'view_models/for_you_view_model.dart';
import 'widgets/home_actions.dart';
import 'widgets/home_dialogs.dart';
import 'widgets/home_hero.dart';
import 'widgets/home_shelf.dart';

/// The start screen: today's stories over a full-screen photo, then short
/// shelves of what is worth looking at now.
class ForYouSection extends StatefulWidget {
  const ForYouSection({
    super.key,
    required this.session,
    required this.onSeeAll,
    required this.onRetry,
    this.now = DateTime.now,
  });

  final AuthenticatedSession session;

  /// Opens the full section behind a shelf.
  final ValueChanged<LibraryTab> onSeeAll;
  final VoidCallback onRetry;

  /// The current time, for the clock and greeting. Tests pin it.
  final DateTime Function() now;

  @override
  State<ForYouSection> createState() => _ForYouSectionState();
}

class _ForYouSectionState extends State<ForYouSection> {
  final _scroll = ScrollController();

  /// Focus was on this page when its content changed, so it belongs here
  /// again once there is something to focus.
  bool _wantsFocus = false;

  AuthenticatedSession get _session => widget.session;
  ForYouViewModel get _viewModel => context.read<ForYouViewModel>();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onState(BuildContext context, ForYouState state) {
    if (TvRegion.maybeOf(context)?.node.hasFocus ?? false) _wantsFocus = true;
    if (_wantsFocus) _restoreFocusSoon();
  }

  /// Hiding a person or a date can take the focused control away.
  void _restoreFocusSoon() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
      final region = TvRegion.maybeOf(context);
      if (region == null) return;
      if (region.node.hasFocus || region.focusRememberedOrFirst()) {
        _wantsFocus = false;
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> _hide(HomeStory story, {bool offerCustomize = false}) async {
    await showHideStoryDialog(
      context,
      viewModel: _viewModel,
      story: story,
      onCustomize: offerCustomize ? _customize : null,
    );
    _afterDialog();
  }

  Future<void> _customize() async {
    await showCustomizeHomeDialog(context, _viewModel);
    _afterDialog();
  }

  void _afterDialog() {
    if (!mounted) return;
    _wantsFocus = true;
    _restoreFocusSoon();
  }

  void _scrollToTop() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients || _scroll.offset == 0) return;
      final duration = ZoraMotion.of(context, ZoraMotion.navigation);
      if (duration == Duration.zero) {
        _scroll.jumpTo(0);
      } else {
        _scroll.animateTo(0, duration: duration, curve: ZoraMotion.standard);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ForYouViewModel, ForYouState>(
      listener: _onState,
      builder: (context, state) {
        final loading = state.status == ForYouStatus.loading;
        final stories = state.feed.stories;
        final header = HomeHeader(now: widget.now);
        if (state.isEmpty && !loading) {
          return _page([
            Padding(padding: _headerPadding, child: header),
            Expanded(child: _emptyOrFailed(state)),
          ]);
        }
        if (stories.isEmpty && loading) {
          return _page([
            Padding(padding: _headerPadding, child: header),
            const Expanded(child: _ShelvesSkeleton()),
          ]);
        }
        final dayMix = stories.length > 1 ? state.feed.dayMix : null;
        return SingleChildScrollView(
          key: const PageStorageKey<String>('for-you'),
          controller: _scroll,
          // The photo and the shelves reach past the column to the edges.
          clipBehavior: Clip.none,
          padding: const EdgeInsets.only(bottom: TvMetrics.scrollEnd),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (stories.isEmpty)
                Padding(padding: _headerPadding, child: header)
              else
                HomeHero(
                  session: _session,
                  stories: stories,
                  header: header,
                  onFocused: _scrollToTop,
                  onPlay: (story) => playAssets(
                    context,
                    session: _session,
                    assets: story.assets,
                  ),
                  onPlayDay: dayMix == null || dayMix.isEmpty
                      ? null
                      : () => playAssets(
                          context,
                          session: _session,
                          assets: dayMix,
                        ),
                  onOpen: _openStory,
                  onOptions: (story) => canHideStory(story, state)
                      ? _hide(story, offerCustomize: true)
                      : _customize(),
                ),
              if (loading)
                const SizedBox(height: 220, child: _ShelvesSkeleton())
              else ...[
                for (final (index, shelf) in state.feed.shelves.indexed)
                  _shelf(shelf, state, stories.isEmpty && index == 0),
                Padding(
                  padding: const EdgeInsets.all(HomeShelfRow.inset),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: TvRegion(
                      debugLabel: 'customize-home-button',
                      child: ZoraButton(
                        key: const ValueKey('home-customize'),
                        label: 'Customize Home',
                        icon: Icons.tune_rounded,
                        onPressed: _customize,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  static const _headerPadding = EdgeInsets.fromLTRB(
    HomeShelfRow.inset,
    0,
    TvMetrics.safeHorizontal - TvMetrics.contentRight,
    Space.s16,
  );

  Widget _page(List<Widget> children) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: children,
  );

  Widget _emptyOrFailed(ForYouState state) {
    if (state.status == ForYouStatus.failure) {
      return SectionError(
        message: state.errorMessage ?? 'Try again in a moment.',
        onRetry: widget.onRetry,
      );
    }
    final settings = state.settings;
    final hidesSomething =
        settings.hiddenDays.isNotEmpty ||
        settings.hiddenPeople.isNotEmpty ||
        settings.hiddenShelves.isNotEmpty;
    return ZoraStatusView(
      kind: ZoraStatusKind.empty,
      title: 'Nothing here yet',
      message: hidesSomething
          ? 'Everything there is to show is hidden from Home on this TV.'
          : 'Photos you add to Immich, and the albums, people and '
                'places they belong to, will appear here.',
      actionLabel: hidesSomething ? 'Customize Home' : null,
      onAction: hidesSomething ? _customize : null,
    );
  }

  void _openStory(HomeStory story) => openStory(
    context,
    session: _session,
    viewModel: _viewModel,
    story: story,
  );

  Widget _shelf(HomeShelf shelf, ForYouState state, bool first) {
    HomeShelfRow row(
      HomeShelfKind kind,
      int count,
      Widget Function(int index, bool autofocus) item,
    ) {
      final tab = _tabFor(shelf.id);
      return HomeShelfRow(
        id: shelf.id.name,
        title: shelf.title,
        kind: kind,
        first: first,
        itemCount: count,
        itemBuilder: (_, index, autofocus) => item(index, autofocus),
        onSeeAll: tab == null ? null : () => widget.onSeeAll(tab),
      );
    }

    void open(AssetCollectionSource source) =>
        AssetCollectionScreen.open(context, session: _session, source: source);

    return switch (shelf) {
      StoryShelf(:final stories) => row(
        HomeShelfKind.collection,
        stories.length,
        (index, autofocus) {
          final story = stories[index];
          return CollectionCard(
            key: ValueKey('home-story-${story.id}'),
            autofocus: autofocus,
            artwork: StoryArtwork(session: _session, asset: story.cover),
            title: story.title,
            subtitle: story.kind == HomeStoryKind.onThisDay
                ? '${story.days?.from.year} · ${photoCount(story.assets.length)}'
                : story.subtitle,
            onPressed: () => _openStory(story),
            onLongPress: canHideStory(story, state) ? () => _hide(story) : null,
          );
        },
      ),
      PhotoShelf(:final photos) => row(
        HomeShelfKind.photo,
        photos.length,
        (index, autofocus) => AssetTile(
          key: ValueKey('home-${shelf.id.name}-${photos[index].id}'),
          session: _session,
          asset: photos[index],
          autofocus: autofocus,
          // The same photo can sit on two shelves.
          hero: false,
          onPressed: () => openAssetViewer(
            context,
            session: _session,
            assets: photos,
            index: index,
          ),
        ),
      ),
      PeopleShelf(:final people) => row(HomeShelfKind.person, people.length, (
        index,
        autofocus,
      ) {
        final person = people[index];
        return CollectionCard(
          key: ValueKey('home-person-${person.id}'),
          autofocus: autofocus,
          circular: true,
          artwork: PersonArtwork(session: _session, person: person),
          title: person.name,
          onPressed: () => open(PersonCollection(person)),
        );
      }),
      AlbumShelf(:final albums) => row(
        HomeShelfKind.collection,
        albums.length,
        (index, autofocus) {
          final album = albums[index];
          return CollectionCard(
            key: ValueKey('home-album-${album.id}'),
            autofocus: autofocus,
            artwork: AlbumArtwork(session: _session, album: album),
            title: album.name,
            subtitle: photoCount(album.assetCount),
            onPressed: () => open(AlbumCollection(album)),
          );
        },
      ),
      PlaceShelf(:final places) => row(
        HomeShelfKind.collection,
        places.length,
        (index, autofocus) {
          final place = places[index];
          return CollectionCard(
            key: ValueKey('home-place-${place.city}-$index'),
            autofocus: autofocus,
            artwork: StoryArtwork(session: _session, asset: place.preview),
            title: place.city,
            subtitle: place.subtitle.isEmpty ? null : place.subtitle,
            onPressed: () => open(PlaceCollection(place)),
          );
        },
      ),
    };
  }

  /// The section that holds all of a shelf, if there is one.
  static LibraryTab? _tabFor(HomeShelfId shelf) => switch (shelf) {
    HomeShelfId.onThisDay => LibraryTab.memories,
    HomeShelfId.recent => LibraryTab.timeline,
    HomeShelfId.people => LibraryTab.people,
    HomeShelfId.albums => LibraryTab.albums,
    HomeShelfId.favorites => LibraryTab.favorites,
    HomeShelfId.places => LibraryTab.places,
    HomeShelfId.months || HomeShelfId.trips || HomeShelfId.rediscover => null,
  };
}

/// Placeholder shelves while Home's data arrives.
class _ShelvesSkeleton extends StatelessWidget {
  const _ShelvesSkeleton();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading',
      child: ClipRect(
        child: OverflowBox(
          alignment: Alignment.topLeft,
          maxWidth: double.infinity,
          maxHeight: double.infinity,
          child: Padding(
            padding: const EdgeInsets.all(Space.s8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var row = 0; row < 3; row++) ...[
                  const LoadingSkeleton(width: 160, height: 24),
                  const SizedBox(height: Space.s16),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < 6; i++) ...[
                        const LoadingSkeleton(
                          width: 200,
                          height: 150,
                          borderRadius: Radii.compact,
                        ),
                        const SizedBox(width: TvMetrics.gridGap + Space.s4),
                      ],
                    ],
                  ),
                  const SizedBox(height: Space.s24),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
