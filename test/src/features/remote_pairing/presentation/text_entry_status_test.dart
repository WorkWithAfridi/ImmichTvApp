import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:immichtv/src/core/design_system/components/on_screen_keyboard/on_screen_keyboard.dart';
import 'package:immichtv/src/features/remote_pairing/domain/pairing_protocol.dart';
import 'package:immichtv/src/features/remote_pairing/domain/pairing_service.dart';
import 'package:immichtv/src/features/remote_pairing/domain/remote_command.dart';
import 'package:immichtv/src/features/remote_pairing/presentation/remote_command_controller.dart';
import 'package:immichtv/src/features/remote_pairing/presentation/tv_remote_actions.dart';

/// The status phones use to show, reset and mask their keyboard.
void main() {
  testWidgets('each field gets its own id, and passwords and PINs are masked', (
    tester,
  ) async {
    final service = _StatusService();
    final controller = RemoteCommandController(
      service: service,
      actions: FocusRemoteActionHandler(RemotePlaybackRegistry()),
    );
    addTearDown(controller.dispose);

    final email = FocusNode(debugLabel: 'email');
    final password = FocusNode(debugLabel: 'password');
    final pin = FocusNode(debugLabel: 'pin');
    final pinKey = FocusNode(debugLabel: 'pinKey');
    final button = FocusNode(debugLabel: 'button');
    final pinController = TextEditingController();
    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: Column(
            children: [
              TextField(focusNode: email),
              TextField(focusNode: password, obscureText: true),
              TextField(
                controller: pinController,
                focusNode: pin,
                readOnly: true,
              ),
              SizedBox(
                height: 300,
                child: OnScreenKeyboard(
                  controller: pinController,
                  focusNode: pin,
                  firstKeyFocusNode: pinKey,
                  type: OnScreenKeyboardType.numeric,
                ),
              ),
              TextButton(
                focusNode: button,
                onPressed: () {},
                child: const Text('Next'),
              ),
            ],
          ),
        ),
      ),
    );
    controller.start();

    Future<TextEntryStatus> focus(FocusNode node) async {
      node.requestFocus();
      await tester.pump();
      return service.textEntry;
    }

    final first = await focus(email);
    expect(first.active, isTrue);
    expect(first.obscured, isFalse);

    final second = await focus(password);
    expect(second.field, isNot(first.field));
    expect(second.obscured, isTrue);

    expect((await focus(button)).active, isFalse);

    final pinStatus = await focus(pin);
    expect(pinStatus.obscured, isTrue);
    expect(pinStatus.numeric, isTrue);
    // Moving onto the PIN's keys stays in the same field.
    expect((await focus(pinKey)).field, pinStatus.field);

    // Going back to a field is a fresh edit on the phone.
    expect((await focus(email)).field, isNot(first.field));
    expect(service.textEntry.toJson().containsKey('text'), isFalse);
  });
}

class _StatusService implements PhonePairingService {
  @override
  TextEntryStatus textEntry = TextEntryStatus.inactive;

  @override
  void setTextEntry(TextEntryStatus status) => textEntry = status;

  @override
  Stream<PairingSnapshot?> get updates => const Stream.empty();

  @override
  Stream<RemoteCommandRequest> get remoteCommands => const Stream.empty();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
