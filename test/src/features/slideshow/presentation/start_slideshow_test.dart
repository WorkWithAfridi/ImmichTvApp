import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:immichtv/src/core/design_system/components/ken_burns.dart';
import 'package:immichtv/src/features/home/presentation/home_screen.dart';
import 'package:immichtv/src/features/slideshow/presentation/slideshow_player_screen.dart';
import 'package:immichtv/src/features/slideshow/presentation/slideshow_setup_dialog.dart';

import '../../../../support/tv_harness.dart';

void main() {
  setUp(
    () => SlideshowOptions.last = const SlideshowOptions(durationSeconds: 5),
  );

  testWidgets('Favorites starts a slideshow with pan and zoom', (
    tester,
  ) async {
    await pumpTv(
      tester,
      HomeScreen(session: demoSession()),
      providers: libraryProviders(),
    );
    await settle(tester);
    await press(tester, LogicalKeyboardKey.arrowLeft);
    await press(tester, LogicalKeyboardKey.arrowDown); // Timeline
    await press(tester, LogicalKeyboardKey.arrowDown); // Favorites
    expect(focusedLabel(), 'rail-favorites');
    await press(tester, LogicalKeyboardKey.enter);
    await settle(tester);

    await tester.tap(find.text('Slideshow'));
    await settle(tester);
    expect(find.byType(SlideshowSetupDialog), findsOneWidget);
    expect(find.text('Pan and zoom'), findsOneWidget);

    // OK on the focused interval starts it; pan and zoom is on by default.
    await press(tester, LogicalKeyboardKey.enter);
    await settle(tester);
    final player = tester.widget<SlideshowPlayerScreen>(
      find.byType(SlideshowPlayerScreen),
    );
    expect(player.kenBurns, isTrue);
    expect(player.assets.every((a) => !a.isVideo), isTrue);
    expect(find.byType(KenBurns), findsOneWidget);

    await press(tester, LogicalKeyboardKey.escape);
    await settle(tester);
    expect(find.byType(SlideshowPlayerScreen), findsNothing);
  });
}
