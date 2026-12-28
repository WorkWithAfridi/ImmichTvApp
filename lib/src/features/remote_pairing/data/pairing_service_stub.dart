import '../domain/pairing_service.dart';
import '../domain/pairing_protocol.dart';
import '../domain/remote_command.dart';

PhonePairingService createPhonePairingService() =>
    _UnsupportedPhonePairingService();

class _UnsupportedPhonePairingService implements PhonePairingService {
  @override
  bool get isSupported => false;

  @override
  PairingSnapshot? get snapshot => null;

  @override
  Stream<PairingSnapshot?> get updates => const Stream.empty();

  @override
  Stream<PhoneOnboardingInput> get onboardingInputs => const Stream.empty();

  @override
  Stream<RemoteCommandRequest> get remoteCommands => const Stream.empty();

  @override
  TextEntryStatus get textEntry => TextEntryStatus.inactive;

  @override
  void setTextEntry(TextEntryStatus status) {}

  @override
  Future<PairingConnection> start({
    PhonePairingMode mode = PhonePairingMode.setup,
    PhoneRemoteTransport transport = PhoneRemoteTransport.wifiServer,
  }) => Future.error(
    const PairingServiceException(PairingServiceFailure.unsupportedPlatform),
  );

  @override
  PairingSnapshot approve() => throw const PairingServiceException(
    PairingServiceFailure.unsupportedPlatform,
  );

  @override
  PairingSnapshot deny() => throw const PairingServiceException(
    PairingServiceFailure.unsupportedPlatform,
  );

  @override
  void resolveRemoteCommand(
    RemoteCommandRequest request,
    RemoteCommandOutcome outcome,
  ) {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
}
