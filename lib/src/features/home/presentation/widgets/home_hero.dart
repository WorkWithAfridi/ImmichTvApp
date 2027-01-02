import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/design_system/components/authenticated_asset_image.dart';
import '../../../../core/design_system/components/zora_buttons.dart';
import '../../../../core/design_system/components/zora_nav_rail.dart';
import '../../../../core/design_system/foundations/zora_colors.dart';
import '../../../../core/design_system/foundations/zora_layout.dart';
import '../../../../core/design_system/foundations/zora_typography.dart';
import '../../../../core/domain/entities/asset_summary.dart';
import '../../../../core/domain/entities/authenticated_session.dart';
import '../../../../core/tv/tv_traversal_policy.dart';
import '../../../library/domain/asset_grouping.dart';
import '../../domain/home_feed.dart';
import 'home_shelf.dart';

/// Home's opening view: one story at a time over its own full-screen photo.
///
/// While the remote rests here the stories change slowly, once around, and
/// then stay put. Next ends that, and so does reduced motion.
class HomeHero extends StatefulWidget {
  const HomeHero({
    super.key,
    required this.session,
    required this.stories,
    required this.header,
    required this.onPlay,
    required this.onOpen,
    required this.onOptions,
    required this.onFocused,
    this.onPlayDay,
  }) : assert(stories.length > 0);

  final AuthenticatedSession session;
  final List<HomeStory> stories;
  final Widget header;
  final ValueChanged<HomeStory> onPlay;
  final ValueChanged<HomeStory> onOpen;
  final ValueChanged<HomeStory> onOptions;

  /// Plays all of today's photos; null when that adds nothing.
  final VoidCallback? onPlayDay;

  /// One of the controls took focus, so the page should show its top.
  final VoidCallback onFocused;

  static const advanceAfter = Duration(seconds: 9);

  @override
  State<HomeHero> createState() => _HomeHeroState();
}

class _HomeHeroState extends State<HomeHero> with WidgetsBindingObserver {
  late String _currentId = widget.stories.first.id;
  late int _turnsLeft = widget.stories.length;
  Timer? _timer;
  bool _hasFocus = false;

  int get _index {
    final index = widget.stories.indexWhere((story) => story.id == _currentId);
    return index < 0 ? 0 : index;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _schedule(); // Reduced motion may have changed.
  }

  @override
  void didUpdateWidget(covariant HomeHero oldWidget) {
    super.didUpdateWidget(oldWidget);
    final before = [for (final story in oldWidget.stories) story.id];
    final after = [for (final story in widget.stories) story.id];
    if (before.join('|') == after.join('|')) return;
    if (!after.contains(_currentId)) {
      // Take the place of the story that went away.
      final place = before.indexOf(_currentId).clamp(0, after.length - 1);
      _currentId = after[place];
    }
    if (_turnsLeft > 0) _turnsLeft = after.length;
    _schedule();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _schedule();

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  bool get _mayAdvance {
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    return _hasFocus &&
        _turnsLeft > 0 &&
        widget.stories.length > 1 &&
        (lifecycle == null || lifecycle == AppLifecycleState.resumed) &&
        !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
  }

  void _schedule() {
    _timer?.cancel();
    if (!_mayAdvance) return;
    _timer = Timer(HomeHero.advanceAfter, () {
      if (!mounted || !_mayAdvance) return;
      _turnsLeft--;
      _showNext();
      _schedule();
    });
  }

  void _showNext() => setState(() {
    _currentId = widget.stories[(_index + 1) % widget.stories.length].id;
  });

  void _onNext() {
    _turnsLeft = 0;
    _timer?.cancel();
    _showNext();
  }

  void _onFocusChange(bool focused) {
    _hasFocus = focused;
    _schedule();
    if (focused) widget.onFocused();
  }

  @override
  Widget build(BuildContext context) {
    final index = _index;
    final story = widget.stories[index];
    final duration = ZoraMotion.of(context, ZoraMotion.large);
    return SizedBox(
      key: const ValueKey('home-hero'),
      height: TvMetrics.heroHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Out to the screen's edges: behind the rail, past the margins and
          // down behind the first shelf.
          Positioned(
            left: -(ZoraNavRail.collapsedWidth + Space.s8),
            right: -TvMetrics.contentRight,
            top: -TvMetrics.safeVertical,
            height: TvMetrics.heroBackdropHeight,
            child: ExcludeSemantics(
              child: _Backdrop(session: widget.session, asset: story.cover),
            ),
          ),
          Positioned.fill(
            left: HomeShelfRow.inset,
            right: TvMetrics.safeHorizontal - TvMetrics.contentRight,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                widget.header,
                Expanded(
                  child: Align(
                    alignment: Alignment.bottomLeft,
                    child: AnimatedSwitcher(
                      duration: duration,
                      switchInCurve: ZoraMotion.enter,
                      switchOutCurve: ZoraMotion.exit,
                      layoutBuilder: (current, previous) => Stack(
                        alignment: Alignment.bottomLeft,
                        children: [
                          if (previous.isNotEmpty) previous.last,
                          ?current,
                        ],
                      ),
                      child: _StoryText(key: ValueKey(story.id), story: story),
                    ),
                  ),
                ),
                const SizedBox(height: Space.s24),
                _controls(story),
                const SizedBox(height: Space.s16),
                _Dots(count: widget.stories.length, index: index),
                const SizedBox(height: Space.s24),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _controls(HomeStory story) {
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: _onFocusChange,
      child: TvRegion(
        debugLabel: 'home-hero',
        primary: true,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: Space.s12,
          children: [
            ZoraButton(
              key: const ValueKey('home-hero-play'),
              label: 'Play',
              icon: Icons.play_arrow_rounded,
              variant: ZoraButtonVariant.primary,
              revealOnFocus: false,
              onPressed: () => widget.onPlay(story),
            ),
            if (widget.onPlayDay case final playDay?)
              Flexible(
                child: ZoraButton(
                  key: const ValueKey('home-hero-play-day'),
                  label: 'Play my day',
                  icon: Icons.today_rounded,
                  revealOnFocus: false,
                  onPressed: playDay,
                ),
              ),
            Flexible(
              child: ZoraButton(
                key: const ValueKey('home-hero-open'),
                label: 'View photos',
                icon: Icons.grid_view_rounded,
                revealOnFocus: false,
                onPressed: () => widget.onOpen(story),
              ),
            ),
            if (widget.stories.length > 1)
              ZoraIconButton(
                key: const ValueKey('home-hero-next'),
                icon: Icons.arrow_forward_rounded,
                label: 'Next',
                onMedia: true,
                revealOnFocus: false,
                onPressed: _onNext,
              ),
            // For every story, so it never vanishes from under the remote.
            ZoraIconButton(
              key: const ValueKey('home-hero-options'),
              icon: Icons.more_horiz_rounded,
              label: 'Options',
              onMedia: true,
              revealOnFocus: false,
              onPressed: () => widget.onOptions(story),
            ),
          ],
        ),
      ),
    );
  }
}

class _StoryText extends StatelessWidget {
  const _StoryText({super.key, required this.story});

  final HomeStory story;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: TvMetrics.heroTextWidth,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            story.overline.toUpperCase(),
            style: ZoraType.overline.copyWith(color: ZoraColors.onMedia),
          ),
          const SizedBox(height: Space.s8),
          Text(
            story.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: ZoraType.hero,
          ),
          const SizedBox(height: Space.s8),
          Text(
            story.subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: ZoraType.bodyLarge.copyWith(
              color: ZoraColors.onMedia,
              fontFeatures: ZoraType.figures,
            ),
          ),
        ],
      ),
    );
  }
}

/// Which story of how many.
class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.index});

  final int count;
  final int index;

  @override
  Widget build(BuildContext context) {
    if (count < 2) return const SizedBox(height: Space.s8);
    return Semantics(
      label: 'Story ${index + 1} of $count',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: Space.s8,
        children: [
          for (var i = 0; i < count; i++)
            AnimatedContainer(
              duration: ZoraMotion.of(context, ZoraMotion.state),
              width: i == index ? Space.s24 : Space.s8,
              height: Space.s8,
              decoration: BoxDecoration(
                color: i == index
                    ? ZoraColors.onMedia
                    : ZoraColors.borderStrong,
                borderRadius: BorderRadius.circular(Radii.pill),
              ),
            ),
        ],
      ),
    );
  }
}

/// The story's photo, fading into the canvas to the left and below. At most
/// two are alive at once: TV boxes have little memory for full-size images.
class _Backdrop extends StatelessWidget {
  const _Backdrop({required this.session, required this.asset});

  final AuthenticatedSession session;
  final AssetSummary asset;

  /// Narrower photos show whole at the right instead of a slice of them.
  static const _minFullWidthRatio = 1.2;

  @override
  Widget build(BuildContext context) {
    const canvas = ZoraColors.canvas;
    return Stack(
      fit: StackFit.expand,
      children: [
        AnimatedSwitcher(
          duration: ZoraMotion.of(context, ZoraMotion.large),
          layoutBuilder: (current, previous) => Stack(
            fit: StackFit.expand,
            children: [if (previous.isNotEmpty) previous.last, ?current],
          ),
          child: KeyedSubtree(key: ValueKey(asset.id), child: _photo()),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                canvas.withValues(alpha: 0.9),
                canvas.withValues(alpha: 0.7),
                canvas.withValues(alpha: 0),
              ],
              stops: const [0, 0.45, 0.8],
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                canvas.withValues(alpha: 0.6),
                canvas.withValues(alpha: 0),
                canvas.withValues(alpha: 0),
                canvas,
              ],
              stops: const [0, 0.2, 0.45, 1],
            ),
          ),
        ),
      ],
    );
  }

  Widget _photo() {
    final ratio = asset.aspectRatio;
    final image = AuthenticatedAssetImage(
      imageUrls: asset.stillUrls,
      placeholderImageUrls: asset.thumbnailUrls,
      loadingOverlay: const SizedBox.shrink(),
      accessToken: session.accessToken,
      authMethod: session.authMethod,
      requiresAuth: asset.requiresAuth,
      // Faces sit in the upper part more often than the lower.
      alignment: const Alignment(0, -0.4),
    );
    if (ratio == null || ratio >= _minFullWidthRatio) return image;
    return ColoredBox(
      color: ZoraColors.canvas,
      child: Align(
        alignment: Alignment.centerRight,
        child: AspectRatio(
          aspectRatio: ratio,
          child: Stack(
            fit: StackFit.expand,
            children: [
              image,
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      ZoraColors.canvas,
                      ZoraColors.canvas.withValues(alpha: 0),
                    ],
                    stops: const [0, 0.3],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The page title with a greeting, and the time and date at the other end.
class HomeHeader extends StatefulWidget {
  const HomeHeader({super.key, required this.now});

  final DateTime Function() now;

  static String greeting(DateTime time) {
    final hour = time.hour;
    if (hour >= 5 && hour < 12) return 'Good morning';
    if (hour >= 12 && hour < 18) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  State<HomeHeader> createState() => _HomeHeaderState();
}

class _HomeHeaderState extends State<HomeHeader> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _tickOnTheMinute();
  }

  void _tickOnTheMinute() {
    _timer = Timer(Duration(seconds: 60 - widget.now().second), () {
      setState(() {});
      _tickOnTheMinute();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final time = widget.now();
    final secondary = ZoraType.secondary.copyWith(
      color: ZoraColors.text,
      fontFeatures: ZoraType.figures,
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('For you', style: ZoraType.h2),
              Text(HomeHeader.greeting(time), style: secondary),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              formatClock(time),
              style: ZoraType.h2.copyWith(fontFeatures: ZoraType.figures),
            ),
            Text(formatDayHeading(time), style: secondary),
          ],
        ),
      ],
    );
  }
}
