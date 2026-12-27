import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:immichtv/src/features/remote_pairing/presentation/phone_remote_dashboard.dart';
import 'package:immichtv/src/features/remote_pairing/domain/remote_command.dart';

void main() {
  testWidgets('renders accessible navigation and dispatches D-pad actions', (
    tester,
  ) async {
    _setPhoneViewport(tester);
    final navigated = <RemoteDirection>[];
    var selected = 0;
    var backed = 0;
    await _pumpDashboard(
      tester,
      isTextEntryActive: false,
      onNavigate: navigated.add,
      onSelect: () => selected++,
      onBack: () => backed++,
    );

    expect(find.bySemanticsLabel('TV navigation pad'), findsOneWidget);
    for (final direction in ['Up', 'Down', 'Left', 'Right']) {
      expect(find.bySemanticsLabel(direction), findsOneWidget);
    }
    expect(find.bySemanticsLabel('OK'), findsOneWidget);
    expect(find.bySemanticsLabel('Type on TV'), findsNothing);

    await tester.tap(find.bySemanticsLabel('Up'));
    await tester.tap(find.bySemanticsLabel('Left'));
    await tester.tap(find.bySemanticsLabel('OK'));
    await tester.tap(find.bySemanticsLabel('Back'));
    expect(navigated, [RemoteDirection.up, RemoteDirection.left]);
    expect(selected, 1);
    expect(backed, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows text controls only while a TV text field is focused', (
    tester,
  ) async {
    _setPhoneViewport(tester);
    var sentText = '';
    var backspaceCount = 0;
    var clearCount = 0;
    var submitCount = 0;
    await _pumpDashboard(
      tester,
      isTextEntryActive: false,
      onSendText: (text) => sentText = text,
      onBackspace: () => backspaceCount++,
      onClearText: () => clearCount++,
      onSubmitText: () => submitCount++,
    );
    expect(find.text('Type on TV'), findsNothing);

    await _pumpDashboard(
      tester,
      isTextEntryActive: true,
      onSendText: (text) => sentText = text,
      onBackspace: () => backspaceCount++,
      onClearText: () => clearCount++,
      onSubmitText: () => submitCount++,
    );
    expect(find.text('Type on TV'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'favorite album');
    await tester.tap(find.byTooltip('Send text to TV'));
    expect(sentText, 'favorite album');
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '',
    );

    await tester.tap(find.text('Backspace'));
    await tester.ensureVisible(find.text('Clear TV field'));
    await tester.tap(find.text('Clear TV field'));
    await tester.ensureVisible(find.text('Done'));
    await tester.tap(find.text('Done'));
    expect(backspaceCount, 1);
    expect(clearCount, 1);
    expect(submitCount, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('fits a narrow phone viewport without layout exceptions', (
    tester,
  ) async {
    _setPhoneViewport(tester, const Size(360, 740));
    await _pumpDashboard(tester, isTextEntryActive: true);
    await tester.pumpAndSettle();

    expect(find.text('Immich TV'), findsOneWidget);
    expect(find.byType(PhoneRemoteDashboard), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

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
  required bool isTextEntryActive,
  ValueChanged<RemoteDirection>? onNavigate,
  VoidCallback? onSelect,
  VoidCallback? onBack,
  ValueChanged<String>? onSendText,
  VoidCallback? onBackspace,
  VoidCallback? onClearText,
  VoidCallback? onSubmitText,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: PhoneRemoteDashboard(
          connectionLabel: 'Immich TV',
          isConnected: true,
          isTextEntryActive: isTextEntryActive,
          onNavigate: onNavigate ?? (_) {},
          onSelect: onSelect ?? () {},
          onBack: onBack ?? () {},
          onSendText: onSendText ?? (_) {},
          onBackspace: onBackspace ?? () {},
          onClearText: onClearText ?? () {},
          onSubmitText: onSubmitText ?? () {},
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}
