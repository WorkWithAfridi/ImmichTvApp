import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:immichtv/src/core/design_system/components/on_screen_keyboard/on_screen_keyboard.dart';
import 'package:immichtv/src/core/tv/tv_text_input.dart';
import 'package:immichtv/src/features/remote_pairing/presentation/tv_remote_actions.dart';

/// Phone and BLE text commands reach the TV through [FocusRemoteActionHandler].
void main() {
  final actions = FocusRemoteActionHandler(RemotePlaybackRegistry());

  Future<void> pumpField(
    WidgetTester tester, {
    required TextEditingController controller,
    required FocusNode focusNode,
    List<TextInputFormatter>? formatters,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: TextField(
            controller: controller,
            focusNode: focusNode,
            inputFormatters: formatters,
          ),
        ),
      ),
    );
    focusNode.requestFocus();
    await tester.pump();
  }

  testWidgets('text set in code is appended to, not prepended', (tester) async {
    final controller = TextEditingController();
    final focusNode = FocusNode();
    await pumpField(tester, controller: controller, focusNode: focusNode);

    // A value with no selection, as text assigned in code can leave behind.
    controller.value = const TextEditingValue(text: 'https://photos');

    expect(actions.insertText('.example.com'), isTrue);
    expect(controller.text, 'https://photos.example.com');
    expect(actions.backspace(), isTrue);
    expect(controller.text, 'https://photos.example.co');
  });

  testWidgets('the field formatters apply to phone text', (tester) async {
    final controller = TextEditingController();
    final focusNode = FocusNode();
    await pumpField(
      tester,
      controller: controller,
      focusNode: focusNode,
      formatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(4),
      ],
    );

    expect(actions.insertText('12ab345'), isTrue);
    expect(controller.text, '1234');
    expect(actions.insertText('9'), isFalse);
  });

  testWidgets('a focused screen keyboard owns typing and its rules', (
    tester,
  ) async {
    final controller = TextEditingController();
    final field = FocusNode(debugLabel: 'pinField');
    final firstKey = FocusNode(debugLabel: 'firstKey');
    var completed = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: Column(
            children: [
              TextField(
                controller: controller,
                focusNode: field,
                readOnly: true,
              ),
              OnScreenKeyboard(
                controller: controller,
                focusNode: field,
                firstKeyFocusNode: firstKey,
                type: OnScreenKeyboardType.numeric,
                allowDecimal: false,
                maxLength: 4,
                onMaxLengthReached: () => completed++,
              ),
            ],
          ),
        ),
      ),
    );

    // Focus on a key, not on the field: still a text target.
    firstKey.requestFocus();
    await tester.pump();
    expect(TvTextInput.targetFor(), isNotNull);

    expect(actions.insertText('1a2'), isTrue);
    expect(controller.text, '12');
    expect(actions.insertText('3456'), isTrue);
    expect(controller.text, '1234');
    await tester.pump();
    expect(completed, 1);

    expect(actions.clearText(), isTrue);
    expect(controller.text, isEmpty);
  });
}
