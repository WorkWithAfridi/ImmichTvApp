import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:immichtv/src/features/remote_pairing/presentation/mobile_experience_shell.dart';

void main() {
  testWidgets('phone can open remote mode before onboarding or sign-in', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
      tester.view.reset();
    });

    await tester.pumpWidget(
      const MaterialApp(
        home: MobileExperienceShell(
          tvExperience: Scaffold(body: Text('Onboarding')),
        ),
      ),
    );

    // Portrait cannot fit the TV layout, so it offers the remote instead.
    expect(find.text('Onboarding'), findsNothing);
    expect(find.text('Turn your phone sideways'), findsOneWidget);
    await tester.tap(find.text('Remote'));
    await tester.pumpAndSettle();

    expect(find.text('Connect to your TV'), findsOneWidget);
    expect(find.text('Scan TV QR code'), findsOneWidget);
  });

  testWidgets('phone shows the TV layout in landscape', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    tester.view.physicalSize = const Size(844, 390);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
      tester.view.reset();
    });

    await tester.pumpWidget(
      const MaterialApp(
        home: MobileExperienceShell(
          tvExperience: Scaffold(body: Text('Onboarding')),
        ),
      ),
    );

    expect(find.text('Onboarding'), findsOneWidget);
    expect(find.text('Remote'), findsOneWidget);
  });

  testWidgets('phone toggle is not shown on TV sized Android layouts', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
      tester.view.reset();
    });

    await tester.pumpWidget(
      const MaterialApp(
        home: MobileExperienceShell(
          tvExperience: Scaffold(body: Text('TV app')),
        ),
      ),
    );

    expect(find.text('TV app'), findsOneWidget);
    expect(find.text('Remote'), findsNothing);
  });
}
