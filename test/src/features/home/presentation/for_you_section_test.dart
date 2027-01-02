import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:immichtv/src/features/home/domain/home_settings.dart';
import 'package:immichtv/src/features/home/presentation/home_screen.dart';
import 'package:immichtv/src/features/home/presentation/widgets/home_hero.dart';
import 'package:immichtv/src/features/library/presentation/collection/asset_collection_screen.dart';
import 'package:immichtv/src/features/slideshow/presentation/slideshow_player_screen.dart';
import 'package:immichtv/src/features/viewer/presentation/asset_viewer_screen.dart';

import '../../../../support/tv_harness.dart';

void main() {
  Future<void> pumpHome(WidgetTester tester, {HomePreferences? home}) async {
    await pumpTv(
      tester,
      HomeScreen(session: demoSession()),
      providers: libraryProviders(home: home),
      onCanvas: true,
    );
    // The demo library answers in steps of about 300 ms.
    await settle(tester);
    await settle(tester);
    await settle(tester);
  }

  /// The Home region holding focus, from its debug label.
  String? focusedRegion() {
    final focus = FocusManager.instance.primaryFocus;
    for (final node in [?focus, ...?focus?.ancestors]) {
      final label = node.debugLabel;
      if (label != null &&
          (label.startsWith('shelf-') || label.startsWith('home-hero'))) {
        return label;
      }
    }
    return null;
  }

  bool hasFocus(WidgetTester tester, String key) {
    final focused = FocusManager.instance.primaryFocus?.context;
    var found = false;
    focused?.visitAncestorElements((element) {
      found = element.widget.key == ValueKey(key);
      return !found;
    });
    return found;
  }

  String storyTitle(WidgetTester tester) => tester
      .widgetList<Text>(
        find.descendant(
          of: find.byKey(const ValueKey('home-hero')),
          matching: find.byType(Text),
        ),
      )
      .firstWhere((text) => text.maxLines == 2)
      .data!;

  Future<void> goTo(WidgetTester tester, String region) async {
    for (var i = 0; i < 9 && focusedRegion() != region; i++) {
      await press(tester, LogicalKeyboardKey.arrowDown);
    }
    expect(focusedRegion(), region);
  }

  testWidgets('opens on a story with Play focused', (tester) async {
    await pumpHome(tester);

    expect(find.text('For you'), findsOneWidget);
    expect(find.byKey(const ValueKey('home-hero')), findsOneWidget);
    expect(hasFocus(tester, 'home-hero-play'), isTrue);
    expect(find.byKey(const ValueKey('home-shelf-onThisDay')), findsOneWidget);
    await endTv(tester);
  });

  testWidgets('Play starts the slideshow without asking', (tester) async {
    await pumpHome(tester);
    await press(tester, LogicalKeyboardKey.enter);
    expect(find.byType(SlideshowPlayerScreen), findsOneWidget);

    await press(tester, LogicalKeyboardKey.escape);
    for (var i = 0; i < 3; i++) {
      if (find.byType(SlideshowPlayerScreen).evaluate().isEmpty) break;
      await press(tester, LogicalKeyboardKey.escape);
    }
    expect(find.byType(SlideshowPlayerScreen), findsNothing);
    expect(hasFocus(tester, 'home-hero-play'), isTrue);
    await endTv(tester);
  });

  testWidgets('View photos opens the story as a collection', (tester) async {
    await pumpHome(tester);
    while (!hasFocus(tester, 'home-hero-open')) {
      await press(tester, LogicalKeyboardKey.arrowRight);
    }
    await press(tester, LogicalKeyboardKey.enter);
    expect(find.byType(AssetCollectionScreen), findsOneWidget);
    await endTv(tester);
  });

  testWidgets('stories go around once by themselves, then stay', (
    tester,
  ) async {
    await pumpHome(tester);
    final stories = tester.widget<HomeHero>(find.byType(HomeHero)).stories;
    expect(stories.length, greaterThan(1));
    expect(storyTitle(tester), stories.first.title);

    for (var i = 1; i <= stories.length; i++) {
      await tester.pump(HomeHero.advanceAfter);
      await settle(tester);
      expect(storyTitle(tester), stories[i % stories.length].title);
    }
    await tester.pump(HomeHero.advanceAfter * 2);
    await settle(tester);
    expect(storyTitle(tester), stories.first.title);
    await endTv(tester);
  });

  testWidgets('stories wait while the remote is on a shelf', (tester) async {
    await pumpHome(tester);
    final title = storyTitle(tester);
    await press(tester, LogicalKeyboardKey.arrowDown);
    await tester.pump(HomeHero.advanceAfter * 2);
    await settle(tester);
    expect(storyTitle(tester), title);
    await endTv(tester);
  });

  testWidgets('reduced motion keeps the first story', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pumpHome(tester);
    final title = storyTitle(tester);
    await tester.pump(HomeHero.advanceAfter * 2);
    await settle(tester);
    expect(storyTitle(tester), title);
    await endTv(tester);
  });

  testWidgets('Next shows the next story and ends the slow change', (
    tester,
  ) async {
    await pumpHome(tester);
    final stories = tester.widget<HomeHero>(find.byType(HomeHero)).stories;
    while (!hasFocus(tester, 'home-hero-next')) {
      await press(tester, LogicalKeyboardKey.arrowRight);
    }
    await press(tester, LogicalKeyboardKey.enter);
    expect(storyTitle(tester), stories[1].title);
    await tester.pump(HomeHero.advanceAfter * 2);
    await settle(tester);
    expect(storyTitle(tester), stories[1].title);
    await endTv(tester);
  });

  testWidgets('Up from the shelves returns to the top of the page', (
    tester,
  ) async {
    await pumpHome(tester);
    final hero = find.byKey(const ValueKey('home-hero'));
    final top = tester.getTopLeft(hero).dy;
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(focusedRegion(), startsWith('shelf-'));
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(tester.getTopLeft(hero).dy, lessThan(top));

    await press(tester, LogicalKeyboardKey.arrowUp);
    await press(tester, LogicalKeyboardKey.arrowUp);
    expect(hasFocus(tester, 'home-hero-play'), isTrue);
    await settle(tester);
    expect(tester.getTopLeft(hero).dy, top);
    await endTv(tester);
  });

  testWidgets('a photo on a shelf opens in the viewer', (tester) async {
    await pumpHome(tester);
    await goTo(tester, 'shelf-rediscover');
    await press(tester, LogicalKeyboardKey.enter);
    expect(find.byType(AssetViewerScreen), findsOneWidget);
    await endTv(tester);
  });

  testWidgets('See all opens the full section', (tester) async {
    await pumpHome(tester);
    await goTo(tester, 'shelf-recent');
    final seeAll = find.byKey(const ValueKey('home-see-all-recent'));
    for (var i = 0; i < 25 && seeAll.evaluate().isEmpty; i++) {
      await press(tester, LogicalKeyboardKey.arrowRight);
    }
    await tester.ensureVisible(seeAll);
    await settle(tester);
    await tester.tap(seeAll);
    await settle(tester);

    expect(find.text('For you'), findsNothing);
    expect(find.text('All years'), findsOneWidget);
    await endTv(tester);
  });

  testWidgets('a year can be hidden from the opening view by remote', (
    tester,
  ) async {
    final home = InMemoryHomePreferences();
    await pumpHome(tester, home: home);
    final story = tester.widget<HomeHero>(find.byType(HomeHero)).stories.first;
    final year = story.days!.from.year;
    while (!hasFocus(tester, 'home-hero-options')) {
      await press(tester, LogicalKeyboardKey.arrowRight);
    }
    await press(tester, LogicalKeyboardKey.enter);
    expect(find.text('Hide from Home'), findsOneWidget);
    await tester.tap(find.text('Hide all of $year'));
    await settle(tester);

    expect(find.text('Hide from Home'), findsNothing);
    final stories = tester.widget<HomeHero>(find.byType(HomeHero)).stories;
    expect(
      stories.map((story) => story.days?.from.year),
      isNot(contains(year)),
    );
    expect(focusedRegion(), 'home-hero');
    final saved = await home.load('demo');
    expect(saved.hidesDay(DateTime.utc(year, 6)), isTrue);
    await endTv(tester);
  });

  testWidgets('Customize Home at the end turns a shelf off', (tester) async {
    final home = InMemoryHomePreferences();
    await pumpHome(tester, home: home);
    final customize = find.byKey(const ValueKey('home-customize'));
    for (var i = 0; i < 10 && !hasFocus(tester, 'home-customize'); i++) {
      await press(tester, LogicalKeyboardKey.arrowDown);
    }
    expect(customize, findsOneWidget);
    expect(hasFocus(tester, 'home-customize'), isTrue);
    await press(tester, LogicalKeyboardKey.enter);
    // The first switch is On this day.
    await press(tester, LogicalKeyboardKey.enter);
    expect((await home.load('demo')).hiddenShelves, {HomeShelfId.onThisDay});
    await press(tester, LogicalKeyboardKey.escape);
    expect(find.byKey(const ValueKey('home-shelf-onThisDay')), findsNothing);
    expect(hasFocus(tester, 'home-customize'), isTrue);
    await endTv(tester);
  });

  testWidgets('hiding a person keeps focus on Home', (tester) async {
    final home = InMemoryHomePreferences();
    await pumpHome(tester, home: home);
    for (var i = 0; i < 10 && !hasFocus(tester, 'home-customize'); i++) {
      await press(tester, LogicalKeyboardKey.arrowDown);
    }
    await press(tester, LogicalKeyboardKey.enter);
    final person = find.byWidgetPredicate(
      (widget) => '${widget.key}'.contains('customize-person-'),
    );
    await tester.ensureVisible(person.first);
    await settle(tester);
    await tester.tap(person.first);
    await settle(tester);
    expect((await home.load('demo')).hiddenPeople, hasLength(1));
    await press(tester, LogicalKeyboardKey.escape);
    await settle(tester);
    expect(find.text('Customize Home'), findsWidgets);
    expect(focusedLabel(), isNot(startsWith('rail-')));
    await endTv(tester);
  });

  test('greeting follows the time of day', () {
    expect(HomeHeader.greeting(DateTime(2026, 1, 1, 8)), 'Good morning');
    expect(HomeHeader.greeting(DateTime(2026, 1, 1, 14)), 'Good afternoon');
    expect(HomeHeader.greeting(DateTime(2026, 1, 1, 21)), 'Good evening');
    expect(HomeHeader.greeting(DateTime(2026, 1, 1, 2)), 'Good evening');
  });
}
