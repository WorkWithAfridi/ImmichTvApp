import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:immichtv/src/features/remote_pairing/domain/pairing_service.dart';
import 'package:immichtv/src/features/remote_pairing/domain/phone_remote.dart';
import 'package:immichtv/src/features/remote_pairing/domain/phone_remote_invitation.dart';
import 'package:immichtv/src/features/remote_pairing/domain/remote_command.dart';
import 'package:immichtv/src/features/remote_pairing/presentation/view_models/phone_remote_view_model.dart';

void main() {
  test('a scanned TV link connects, and a bad one explains itself', () async {
    final remote = _FakeRemote();
    final viewModel = PhoneRemoteViewModel(remote);
    addTearDown(viewModel.close);

    await viewModel.connectFromQr('https://example.com/not-a-pairing');
    expect(remote.invitations, isEmpty);
    expect(viewModel.state.message, contains("isn't an Immich TV pairing"));

    await viewModel.connectFromQr(' ${_wifiQr()} ');
    expect(remote.invitations.single.sessionId, 'tv-session_123');
    expect(viewModel.state.link, PhoneRemoteLink.connecting);
    expect(viewModel.state.message, isNull);

    remote.emit(
      const PhoneRemoteSnapshot(
        link: PhoneRemoteLink.connected,
        transport: PhoneRemoteTransportKind.wifiServer,
      ),
    );
    await pumpEventQueue();
    expect(viewModel.state.isConnected, isTrue);
    expect(viewModel.state.connectionLabel, 'TV Server');
  });

  test('typing sends one edit per pause, as the difference', () async {
    final remote = _FakeRemote();
    final viewModel = PhoneRemoteViewModel(remote, textFlushDelay: _pause);
    addTearDown(viewModel.close);
    remote.emit(_typingIn(1));
    await pumpEventQueue();

    viewModel
      ..typed('b')
      ..typed('be')
      ..typed('bea');
    expect(remote.sent, isEmpty);
    await _settle();
    expect(remote.sentText, ['edit:0:bea']);

    viewModel.typed('bean');
    await _settle();
    viewModel.typed('bear');
    await _settle();
    expect(remote.sentText, ['edit:0:bea', 'edit:0:n', 'edit:1:r']);
  });

  test('Done flushes pending typing first, then submits', () async {
    final remote = _FakeRemote();
    final viewModel = PhoneRemoteViewModel(remote, textFlushDelay: _pause);
    addTearDown(viewModel.close);
    remote.emit(_typingIn(1));
    await pumpEventQueue();

    viewModel
      ..typed('cats')
      ..submitTyping();
    expect(remote.sentText, ['edit:0:cats', 'submitText']);
    await _settle();
    expect(remote.sentText, hasLength(2));
  });

  test('a different TV field starts the phone text over', () async {
    final remote = _FakeRemote();
    final viewModel = PhoneRemoteViewModel(remote, textFlushDelay: _pause);
    addTearDown(viewModel.close);
    remote.emit(_typingIn(1));
    await pumpEventQueue();
    viewModel
      ..typed('me@example.com')
      ..flushTyping();

    remote.emit(_typingIn(2));
    await pumpEventQueue();
    viewModel
      ..typed('p')
      ..flushTyping();

    // No backspaces for the old field's text.
    expect(remote.sentText.last, 'edit:0:p');
    expect(viewModel.state.textEntry.field, 2);
  });

  test('a playback key with nothing playing says so', () async {
    final remote = _FakeRemote()..outcome = RemoteCommandOutcome.unavailable;
    final viewModel = PhoneRemoteViewModel(remote);
    addTearDown(viewModel.close);

    viewModel.command(const PhoneCommand.togglePlayback());
    await pumpEventQueue();
    expect(viewModel.state.message, 'Nothing is playing on the TV.');

    viewModel.clearMessage();
    viewModel.navigate(RemoteDirection.up);
    await pumpEventQueue();
    expect(viewModel.state.message, isNull);
  });

  test('a lost connection is reported; a chosen disconnect is not', () async {
    final remote = _FakeRemote();
    final viewModel = PhoneRemoteViewModel(remote);
    addTearDown(viewModel.close);

    remote.emit(const PhoneRemoteSnapshot(link: PhoneRemoteLink.connected));
    await pumpEventQueue();
    await viewModel.disconnect();
    await pumpEventQueue();
    expect(viewModel.state.link, PhoneRemoteLink.idle);
    expect(viewModel.state.message, isNull);

    remote
      ..emit(const PhoneRemoteSnapshot(link: PhoneRemoteLink.connected))
      ..emit(
        const PhoneRemoteSnapshot(problem: PhoneRemoteProblem.connectionLost),
      );
    await pumpEventQueue();
    expect(viewModel.state.message, contains('connection ended'));
  });

  test('closing the ViewModel disposes the remote', () async {
    final remote = _FakeRemote();
    await PhoneRemoteViewModel(remote).close();
    expect(remote.disposed, isTrue);
  });
}

const _pause = Duration(milliseconds: 20);

Future<void> _settle() => Future<void>.delayed(_pause * 3);

PhoneRemoteSnapshot _typingIn(int field) => PhoneRemoteSnapshot(
  link: PhoneRemoteLink.connected,
  textEntry: TextEntryStatus(active: true, field: field),
);

String _wifiQr() {
  final payload = base64Url
      .encode(
        utf8.encode(
          jsonEncode({
            'v': 1,
            'sessionId': 'tv-session_123',
            'endpoint': 'http://192.168.1.40:36043',
            'mode': 'remote',
            'transport': 'wifiServer',
          }),
        ),
      )
      .replaceAll('=', '');
  return 'http://192.168.1.40:36043/#$payload';
}

class _FakeRemote implements PhoneRemote {
  final _controller = StreamController<PhoneRemoteSnapshot>.broadcast(
    sync: true,
  );
  final invitations = <PhoneRemoteInvitation>[];
  final sent = <PhoneCommand>[];
  RemoteCommandOutcome outcome = RemoteCommandOutcome.ok;
  bool disposed = false;

  @override
  PhoneRemoteSnapshot snapshot = const PhoneRemoteSnapshot();

  List<String> get sentText => [
    for (final command in sent)
      command.type == RemoteCommandType.editText
          ? 'edit:${command.deleteCount}:${command.text}'
          : command.type.name,
  ];

  void emit(PhoneRemoteSnapshot next) {
    snapshot = next;
    _controller.add(next);
  }

  @override
  Stream<PhoneRemoteSnapshot> get snapshots => _controller.stream;

  @override
  Future<void> connect(PhoneRemoteInvitation invitation) async {
    invitations.add(invitation);
  }

  @override
  Future<RemoteCommandOutcome?> send(PhoneCommand command) async {
    sent.add(command);
    return outcome;
  }

  @override
  Future<void> cancel() async {}

  @override
  Future<void> disconnect() async => emit(const PhoneRemoteSnapshot());

  @override
  Future<void> dispose() async {
    disposed = true;
    await _controller.close();
  }
}
