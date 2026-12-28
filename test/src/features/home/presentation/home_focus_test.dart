import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:immichtv/src/features/home/presentation/home_screen.dart';

import '../../../../support/tv_harness.dart';

void main() {
  testWidgets('home starts on the first photo and Left enters the rail on '
      'the open section', (tester) async {
    await pumpTv(
      tester,
      HomeScreen(session: demoSession()),
      providers: libraryProviders(),
    );
    await settle(tester);
    expect(focusedLabel(), isNot(startsWith('rail-')));

    await press(tester, LogicalKeyboardKey.arrowLeft);
    expect(focusedLabel(), 'rail-home');
    await endTv(tester);
  });

  testWidgets('opening a section from the rail moves focus into it', (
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
    await press(tester, LogicalKeyboardKey.arrowDown); // Albums
    expect(focusedLabel(), 'rail-albums');
    await press(tester, LogicalKeyboardKey.enter);
    expect(focusedLabel(), isNot(startsWith('rail-')));
    expect(find.text('Albums'), findsWidgets);
    await endTv(tester);
  });

  testWidgets('Back walks content, rail, Home', (tester) async {
    await pumpTv(
      tester,
      HomeScreen(session: demoSession()),
      providers: libraryProviders(),
    );
    await settle(tester);
    await press(tester, LogicalKeyboardKey.arrowLeft);
    await press(tester, LogicalKeyboardKey.arrowDown); // Timeline
    await press(tester, LogicalKeyboardKey.arrowDown); // Favorites
    await press(tester, LogicalKeyboardKey.enter); // open Favorites
    expect(focusedLabel(), isNot(startsWith('rail-')));

    await press(tester, LogicalKeyboardKey.escape);
    expect(focusedLabel(), 'rail-favorites');
    await press(tester, LogicalKeyboardKey.escape);
    expect(focusedLabel(), 'rail-home');
    expect(find.text('For you'), findsOneWidget);
    await endTv(tester);
  });
}
