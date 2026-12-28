import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:immichtv/src/features/home/presentation/for_you_section.dart';
import 'package:immichtv/src/features/home/presentation/home_screen.dart';
import 'package:immichtv/src/features/viewer/presentation/asset_viewer_screen.dart';

import '../../../../support/tv_harness.dart';

void main() {
  Future<void> pumpHome(WidgetTester tester) async {
    await pumpTv(
      tester,
      HomeScreen(session: demoSession()),
      providers: libraryProviders(),
    );
    await settle(tester);
  }

  /// The shelf a focused widget sits in, from its region's debug label.
  String? focusedShelf() {
    final focus = FocusManager.instance.primaryFocus;
    for (final node in [?focus, ...?focus?.ancestors]) {
      final label = node.debugLabel;
      if (label != null && label.startsWith('shelf-')) return label;
    }
    return null;
  }

  testWidgets('Home is the start screen and shows its shelves', (
    tester,
  ) async {
    await pumpHome(tester);

    expect(find.text('For you'), findsOneWidget);
    expect(find.byKey(const ValueKey('home-shelf-latest')), findsOneWidget);
    expect(find.byKey(const ValueKey('home-shelf-favorites')), findsOneWidget);
    expect(find.byKey(const ValueKey('home-shelf-albums')), findsOneWidget);
    // Focus starts on the first item of the first shelf.
    expect(focusedShelf(), isNotNull);
    await endTv(tester);
  });

  testWidgets('Down moves between shelves and OK opens a photo', (
    tester,
  ) async {
    await pumpHome(tester);
    final first = focusedShelf();

    await press(tester, LogicalKeyboardKey.arrowDown);
    final second = focusedShelf();
    expect(second, isNotNull);
    expect(second, isNot(first));

    await press(tester, LogicalKeyboardKey.arrowUp);
    expect(focusedShelf(), first);

    // Move to the Latest shelf and open its first photo.
    for (var i = 0; i < 4 && focusedShelf() != 'shelf-latest'; i++) {
      await press(tester, LogicalKeyboardKey.arrowDown);
    }
    expect(focusedShelf(), 'shelf-latest');
    await press(tester, LogicalKeyboardKey.enter);
    expect(find.byType(AssetViewerScreen), findsOneWidget);
    await endTv(tester);
  });

  testWidgets('See all opens the full section', (tester) async {
    await pumpHome(tester);
    for (var i = 0; i < 4 && focusedShelf() != 'shelf-latest'; i++) {
      await press(tester, LogicalKeyboardKey.arrowDown);
    }
    // The card ends the shelf: walk right along it until it is built.
    final seeAll = find.byKey(const ValueKey('home-see-all-latest'));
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

  test('greeting follows the time of day', () {
    expect(ForYouSection.greeting(DateTime(2026, 1, 1, 8)), 'Good morning');
    expect(ForYouSection.greeting(DateTime(2026, 1, 1, 14)), 'Good afternoon');
    expect(ForYouSection.greeting(DateTime(2026, 1, 1, 21)), 'Good evening');
    expect(ForYouSection.greeting(DateTime(2026, 1, 1, 2)), 'Good evening');
  });
}
