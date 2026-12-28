import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:immichtv/src/features/remote_pairing/domain/pairing_service.dart';
import 'package:immichtv/src/features/remote_pairing/presentation/phone_remote_dashboard.dart';

void main() {
  testWidgets('tapping the pad sends arrows and OK', (tester) async {
    _setPhoneViewport(tester);
    final calls = <String>[];
    await _pumpDashboard(tester, calls: calls);

    expect(find.bySemanticsLabel('TV navigation pad'), findsOneWidget);
    for (final direction in ['Up', 'Down', 'Left', 'Right', 'OK']) {
      expect(find.bySemanticsLabel(direction), findsOneWidget);
    }
    expect(find.bySemanticsLabel('Type on TV'), findsNothing);

    await tester.tap(find.bySemanticsLabel('Up'));
    await tester.tap(find.bySemanticsLabel('Left'));
    await tester.tap(find.bySemanticsLabel('OK'));
    await tester.tap(find.text('Back'));
    expect(calls, ['navigate:up', 'navigate:left', 'select', 'back']);
  });

  testWidgets('swiping on the pad moves one step per swipe length', (
    tester,
  ) async {
    _setPhoneViewport(tester);
    final calls = <String>[];
    await _pumpDashboard(tester, calls: calls);

    final pad = tester.getCenter(find.bySemanticsLabel('TV navigation pad'));
    final gesture = await tester.startGesture(pad, kind: PointerDeviceKind.touch);
    await gesture.moveBy(const Offset(40, 0));
    await gesture.moveBy(const Offset(60, 0));
    await gesture.moveBy(const Offset(0, -60));
    await gesture.up();
    await tester.pump();

    // A swipe starting on OK never also selects.
    expect(calls, ['navigate:right', 'navigate:right', 'navigate:up']);
  });

  testWidgets('holding an arrow repeats until released', (tester) async {
    _setPhoneViewport(tester);
    final calls = <String>[];
    await _pumpDashboard(tester, calls: calls);

    final gesture = await tester.startGesture(
      tester.getCenter(find.bySemanticsLabel('Down')),
    );
    await tester.pump(const Duration(milliseconds: 420));
    await tester.pump(const Duration(milliseconds: 160));
    await tester.pump(const Duration(milliseconds: 160));
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 500));

    expect(calls, ['navigate:down', 'navigate:down', 'navigate:down']);
  });

  testWidgets('the keyboard shows for a TV field and reports each change', (
    tester,
  ) async {
    _setPhoneViewport(tester);
    final calls = <String>[];
    await _pumpDashboard(tester, calls: calls);
    expect(find.text('TYPING ON TV'), findsNothing);

    await _pumpDashboard(
      tester,
      calls: calls,
      textEntry: const TextEntryStatus(active: true, field: 1),
    );
    expect(find.text('TYPING ON TV'), findsOneWidget);
    expect(find.text('Live'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'beach');
    await tester.tap(find.text('Done'));
    await tester.tap(find.text('Clear'));
    expect(calls, ['text:beach', 'submit', 'clear']);
    expect(_field(tester).controller!.text, isEmpty);
  });

  testWidgets('a new TV field starts empty, and passwords are masked', (
    tester,
  ) async {
    _setPhoneViewport(tester);
    await _pumpDashboard(
      tester,
      textEntry: const TextEntryStatus(active: true, field: 1),
    );
    await tester.enterText(find.byType(TextField), 'me@example.com');

    await _pumpDashboard(
      tester,
      textEntry: const TextEntryStatus(active: true, field: 2, obscured: true),
    );
    expect(_field(tester).controller!.text, isEmpty);
    expect(_field(tester).obscureText, isTrue);
    expect(find.text('Hidden'), findsOneWidget);
  });

  testWidgets('fits a narrow phone without layout errors', (tester) async {
    _setPhoneViewport(tester, const Size(360, 740));
    await _pumpDashboard(
      tester,
      textEntry: const TextEntryStatus(active: true, field: 1),
      message: 'Nothing is playing on the TV.',
    );

    expect(find.text('! Nothing is playing on the TV.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

TextField _field(WidgetTester tester) =>
    tester.widget<TextField>(find.byType(TextField));

void _setPhoneViewport(
  WidgetTester tester, [
  Size size = const Size(420, 900),
]) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _pumpDashboard(
  WidgetTester tester, {
  List<String>? calls,
  TextEntryStatus textEntry = TextEntryStatus.inactive,
  String? message,
}) async {
  final log = calls ?? <String>[];
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: PhoneRemoteDashboard(
          connectionLabel: 'TV Server',
          textEntry: textEntry,
          message: message,
          onNavigate: (direction) => log.add('navigate:${direction.name}'),
          onSelect: () => log.add('select'),
          onBack: () => log.add('back'),
          onTextChanged: (text) => log.add('text:$text'),
          onClearText: () => log.add('clear'),
          onSubmitText: () => log.add('submit'),
          onTogglePlayback: () => log.add('play'),
          onDisconnect: () => log.add('disconnect'),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 500));
}
