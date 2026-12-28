import 'pairing_service.dart';
import 'phone_remote_invitation.dart';
import 'remote_command.dart';

enum PhoneRemoteClientFailure {
  invalidInvitation,
  pairingRejected,
  disconnected,
  invalidResponse,
  requestFailed,
}

class PhoneRemoteClientException implements Exception {
  const PhoneRemoteClientException(this.failure);

  final PhoneRemoteClientFailure failure;

  @override
  String toString() => 'PhoneRemoteClientException($failure)';
}

/// One command from the phone, before it gets a sequence number. Builds the
/// strict shape `RemoteCommand.fromJson` accepts on the TV.
class PhoneCommand {
  const PhoneCommand._(
    this.type, {
    this.direction,
    this.text,
    this.deleteCount,
    this.seconds,
  });

  const PhoneCommand.navigate(RemoteDirection direction)
    : this._(RemoteCommandType.navigate, direction: direction);
  const PhoneCommand.select() : this._(RemoteCommandType.select);
  const PhoneCommand.back() : this._(RemoteCommandType.back);
  const PhoneCommand.clearText() : this._(RemoteCommandType.clearText);
  const PhoneCommand.submitText() : this._(RemoteCommandType.submitText);
  const PhoneCommand.togglePlayback()
    : this._(RemoteCommandType.togglePlayback);
  const PhoneCommand.disconnect() : this._(RemoteCommandType.disconnect);
  const PhoneCommand.seekBy(int seconds)
    : this._(RemoteCommandType.seekBy, seconds: seconds);
  const PhoneCommand.editText(int deleteCount, String text)
    : this._(RemoteCommandType.editText, deleteCount: deleteCount, text: text);

  final RemoteCommandType type;
  final RemoteDirection? direction;
  final String? text;
  final int? deleteCount;
  final int? seconds;

  bool get isMove => type == RemoteCommandType.navigate;

  /// The wire payload; `RemoteCommand.fromJson` validates it, so a bad value
  /// fails here instead of on the TV.
  Map<String, Object?> toJson(int sequence) => RemoteCommand.fromJson({
    'v': RemoteCommand.protocolVersion,
    'type': 'remoteCommand',
    'seq': sequence,
    'command': type.name,
    'direction': ?direction?.name,
    'deleteCount': ?deleteCount,
    'text': ?text,
    'seconds': ?seconds,
  }).toJson();

  @override
  String toString() => 'PhoneCommand($type)';
}

/// The smallest edit at the end of [previous] that turns it into [next], in
/// UTF-16 units (as the TV deletes them), never splitting a surrogate pair.
/// Null when nothing changed. Mirrors `textEdit` in phone_companion.
({int deleteCount, String text})? textEditBetween(
  String previous,
  String next,
) {
  if (previous == next) return null;
  var common = 0;
  final limit = previous.length < next.length ? previous.length : next.length;
  while (common < limit &&
      previous.codeUnitAt(common) == next.codeUnitAt(common)) {
    common++;
  }
  if (common > 0 && common < previous.length) {
    final unit = previous.codeUnitAt(common - 1);
    if (unit >= 0xD800 && unit <= 0xDBFF) common--;
  }
  return (deleteCount: previous.length - common, text: next.substring(common));
}

enum PhoneRemoteLink { idle, finding, connecting, connected }

/// Why the remote stopped or could not start. The screen words it.
enum PhoneRemoteProblem {
  invalidInvitation,
  pairingRejected,
  unreachable,
  connectionLost,
  bluetoothPermissionDenied,
  bluetoothOff,
  bluetoothUnsupported,
  bluetoothUnavailable,
  bluetoothFailed,
  nothingPlaying,
  rejected,
}

/// What the phone knows about its connection to the TV.
class PhoneRemoteSnapshot {
  const PhoneRemoteSnapshot({
    this.link = PhoneRemoteLink.idle,
    this.tvName,
    this.transport,
    this.textEntry = TextEntryStatus.inactive,
    this.problem,
  });

  final PhoneRemoteLink link;

  /// The Bluetooth TV's advertised name, when it has one.
  final String? tvName;
  final PhoneRemoteTransportKind? transport;
  final TextEntryStatus textEntry;
  final PhoneRemoteProblem? problem;

  bool get isConnected => link == PhoneRemoteLink.connected;
}

/// The phone's side of a remote session, over TV Server Wi-Fi or Bluetooth.
/// Commands are sent one at a time, in order: the TV accepts each sequence
/// number exactly once.
abstract interface class PhoneRemote {
  PhoneRemoteSnapshot get snapshot;

  Stream<PhoneRemoteSnapshot> get snapshots;

  /// Pairs over Wi-Fi, or starts looking for the Bluetooth TV. Throws a
  /// [PhoneRemoteClientException] for a bad invitation.
  Future<void> connect(PhoneRemoteInvitation invitation);

  /// Sends [command] after any still in flight. Surplus moves may be dropped
  /// so a held arrow never builds up a lag.
  Future<RemoteCommandOutcome?> send(PhoneCommand command);

  /// Stops looking for a Bluetooth TV.
  Future<void> cancel();

  Future<void> disconnect();

  Future<void> dispose();
}

typedef PhoneRemoteFactory = PhoneRemote Function();
