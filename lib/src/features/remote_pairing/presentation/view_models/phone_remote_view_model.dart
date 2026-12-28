import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/pairing_service.dart';
import '../../domain/phone_remote.dart';
import '../../domain/phone_remote_invitation.dart';
import '../../domain/remote_command.dart';

class PhoneRemoteViewState extends Equatable {
  const PhoneRemoteViewState({
    this.link = PhoneRemoteLink.idle,
    this.connectionLabel = 'Not connected',
    this.textEntry = TextEntryStatus.inactive,
    this.message,
  });

  final PhoneRemoteLink link;
  final String connectionLabel;

  /// The TV's focused text field; the phone keyboard shows while active.
  final TextEntryStatus textEntry;

  /// A problem to show, worded for people.
  final String? message;

  bool get isConnected => link == PhoneRemoteLink.connected;
  bool get isBusy =>
      link == PhoneRemoteLink.finding || link == PhoneRemoteLink.connecting;

  PhoneRemoteViewState copyWith({
    PhoneRemoteLink? link,
    String? connectionLabel,
    TextEntryStatus? textEntry,
    String? Function()? message,
  }) => PhoneRemoteViewState(
    link: link ?? this.link,
    connectionLabel: connectionLabel ?? this.connectionLabel,
    textEntry: textEntry ?? this.textEntry,
    message: message != null ? message() : this.message,
  );

  @override
  List<Object?> get props => [link, connectionLabel, textEntry, message];
}

/// Drives the phone remote: connecting from a scanned QR, sending commands,
/// and mirroring typing into the TV's focused field, one edit per pause.
class PhoneRemoteViewModel extends Cubit<PhoneRemoteViewState> {
  PhoneRemoteViewModel(
    this._remote, {
    this.textFlushDelay = const Duration(milliseconds: 120),
  }) : super(const PhoneRemoteViewState()) {
    _subscription = _remote.snapshots.listen(_onSnapshot);
  }

  final PhoneRemote _remote;
  final Duration textFlushDelay;
  late final StreamSubscription<PhoneRemoteSnapshot> _subscription;
  Timer? _textFlush;

  /// What the phone field holds, and what of it the TV already has.
  String _typed = '';
  String _sent = '';

  Future<void> connectFromQr(String value) async {
    final PhoneRemoteInvitation invitation;
    try {
      invitation = PhoneRemoteInvitation.parse(value.trim());
    } on PhoneRemoteClientException {
      emit(
        state.copyWith(
          message: () => _messageFor(PhoneRemoteProblem.invalidInvitation),
        ),
      );
      return;
    }
    emit(state.copyWith(link: PhoneRemoteLink.connecting, message: () => null));
    await _remote.connect(invitation);
  }

  void navigate(RemoteDirection direction) =>
      command(PhoneCommand.navigate(direction));

  void command(PhoneCommand command) {
    unawaited(
      _remote.send(command).then((outcome) {
        if (isClosed) return;
        final playback =
            command.type == RemoteCommandType.togglePlayback ||
            command.type == RemoteCommandType.seekBy;
        if (playback && outcome == RemoteCommandOutcome.unavailable) {
          emit(
            state.copyWith(
              message: () => _messageFor(PhoneRemoteProblem.nothingPlaying),
            ),
          );
        } else if (outcome == RemoteCommandOutcome.invalid) {
          emit(
            state.copyWith(
              message: () => _messageFor(PhoneRemoteProblem.rejected),
            ),
          );
        }
      }),
    );
  }

  /// The phone field changed; sends the difference after a short pause.
  void typed(String value) {
    _typed = value;
    _textFlush?.cancel();
    _textFlush = Timer(textFlushDelay, flushTyping);
  }

  void flushTyping() {
    _textFlush?.cancel();
    final edit = textEditBetween(_sent, _typed);
    if (edit == null) return;
    _sent = _typed;
    command(PhoneCommand.editText(edit.deleteCount, edit.text));
  }

  void clearTyping() {
    _resetTyping();
    command(const PhoneCommand.clearText());
  }

  void submitTyping() {
    flushTyping();
    command(const PhoneCommand.submitText());
  }

  void clearMessage() {
    if (state.message != null) emit(state.copyWith(message: () => null));
  }

  Future<void> cancel() => _remote.cancel();

  /// Ends the session; the TV forgets this phone.
  Future<void> disconnect() async {
    _resetTyping();
    await _remote.disconnect();
    if (!isClosed) emit(state.copyWith(message: () => null));
  }

  void _onSnapshot(PhoneRemoteSnapshot snapshot) {
    final entry = snapshot.textEntry;
    if (!entry.active || entry.field != state.textEntry.field) _resetTyping();
    emit(
      PhoneRemoteViewState(
        link: snapshot.link,
        connectionLabel: switch (snapshot) {
          PhoneRemoteSnapshot(link: PhoneRemoteLink.idle) => 'Not connected',
          PhoneRemoteSnapshot(tvName: final name?) => name,
          PhoneRemoteSnapshot(transport: PhoneRemoteTransportKind.bluetooth) =>
            'Bluetooth',
          _ => 'TV Server',
        },
        textEntry: entry,
        message: snapshot.problem == null
            ? (snapshot.link == PhoneRemoteLink.idle ? state.message : null)
            : _messageFor(snapshot.problem!),
      ),
    );
  }

  void _resetTyping() {
    _textFlush?.cancel();
    _typed = '';
    _sent = '';
  }

  static String _messageFor(PhoneRemoteProblem problem) => switch (problem) {
    PhoneRemoteProblem.invalidInvitation =>
      "That isn't an Immich TV pairing code. Scan the QR on the TV.",
    PhoneRemoteProblem.pairingRejected =>
      'The TV turned this pairing down. Start a new pairing QR on the TV.',
    PhoneRemoteProblem.unreachable =>
      "Couldn't reach the TV. Check the phone and TV share a Wi-Fi network.",
    PhoneRemoteProblem.connectionLost =>
      'The connection ended. Scan the TV QR again.',
    PhoneRemoteProblem.bluetoothPermissionDenied =>
      'Allow Bluetooth access to connect to your TV.',
    PhoneRemoteProblem.bluetoothOff => 'Turn on Bluetooth, then scan again.',
    PhoneRemoteProblem.bluetoothUnsupported =>
      "This phone can't use Bluetooth for the remote. Use TV Server on the TV.",
    PhoneRemoteProblem.bluetoothUnavailable =>
      "Bluetooth couldn't start. Try again.",
    PhoneRemoteProblem.bluetoothFailed =>
      "Couldn't connect over Bluetooth. Keep the TV pairing screen open.",
    PhoneRemoteProblem.nothingPlaying => 'Nothing is playing on the TV.',
    PhoneRemoteProblem.rejected => "The TV didn't accept that. Try again.",
  };

  @override
  Future<void> close() async {
    _textFlush?.cancel();
    await _subscription.cancel();
    await _remote.dispose();
    return super.close();
  }
}
