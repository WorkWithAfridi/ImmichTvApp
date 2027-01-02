import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:immichtv/src/core/domain/repositories/playback_preferences.dart';
import 'package:immichtv/src/core/domain/repositories/screensaver_preferences.dart';
import 'package:immichtv/src/core/design_system/components/on_screen_keyboard/on_screen_keyboard.dart';
import 'package:immichtv/src/core/domain/entities/authenticated_session.dart';
import 'package:immichtv/src/core/domain/entities/saved_profile.dart';
import 'package:immichtv/src/core/domain/entities/server_config.dart';
import 'package:immichtv/src/core/domain/entities/user_profile.dart';
import 'package:immichtv/src/core/domain/repositories/auth_repository.dart';
import 'package:immichtv/src/features/remote_pairing/domain/pairing_protocol.dart';
import 'package:immichtv/src/features/remote_pairing/domain/pairing_service.dart';
import 'package:immichtv/src/features/remote_pairing/domain/remote_command.dart';
import 'package:immichtv/src/features/settings/presentation/settings_section.dart';
import 'package:immichtv/src/features/settings/presentation/view_models/settings_view_model.dart';

import '../../../../support/tv_harness.dart';

Future<void> _pumpSettings(
  WidgetTester tester,
  _FakeAuthRepository repository, {
  PhonePairingService? pairing,
  VoidCallback? onCustomizeHome,
}) async {
  final session = _session();
  await pumpTv(
    tester,
    BlocProvider(
      create: (_) => SettingsViewModel(
        authRepository: repository,
        session: session,
        playbackPreferences: InMemoryPlaybackPreferences(),
      ),
      child: Scaffold(
        body: SettingsSection(
          session: session,
          onCustomizeHome: onCustomizeHome,
        ),
      ),
    ),
    providers: [
      RepositoryProvider<AuthRepository>.value(value: repository),
      RepositoryProvider<ScreensaverPreferences>.value(
        value: InMemoryScreensaverPreferences(),
      ),
      if (pairing != null)
        RepositoryProvider<PhonePairingService>.value(value: pairing),
    ],
  );
  await settle(tester);
}

Future<void> _focusRow(WidgetTester tester, String title) async {
  for (var i = 0; i < 12; i++) {
    final focused = FocusManager.instance.primaryFocus?.context;
    if (focused != null &&
        find
            .descendant(
              of: find.byWidget(focused.widget),
              matching: find.text(title),
            )
            .evaluate()
            .isNotEmpty) {
      return;
    }
    await press(tester, LogicalKeyboardKey.arrowDown);
  }
  fail('Could not reach "$title" with the remote');
}

void main() {
  testWidgets('Customize Home is reachable with the remote', (tester) async {
    var opened = 0;
    await _pumpSettings(
      tester,
      _FakeAuthRepository(profile: _savedProfile(pinEnabled: false)),
      onCustomizeHome: () => opened++,
    );
    await _focusRow(tester, 'Customize Home');
    await press(tester, LogicalKeyboardKey.enter);
    expect(opened, 1);
    await endTv(tester);
  });

  testWidgets('settings opens on the first row with the remote', (
    tester,
  ) async {
    final repository = _FakeAuthRepository(
      profile: _savedProfile(pinEnabled: false),
    );
    await _pumpSettings(tester, repository);

    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Profile PIN'), findsOneWidget);
    expect(
      find.text('No PIN required when switching to this profile.'),
      findsOneWidget,
    );
    expect(FocusManager.instance.primaryFocus?.context, isNotNull);
    expect(
      find.descendant(
        of: find.byWidget(FocusManager.instance.primaryFocus!.context!.widget),
        matching: find.text('Switch profile'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('turning the PIN on asks for a PIN on the TV number pad', (
    tester,
  ) async {
    final repository = _FakeAuthRepository(
      profile: _savedProfile(pinEnabled: false),
    );
    await _pumpSettings(tester, repository);

    await _focusRow(tester, 'Profile PIN');
    await press(tester, LogicalKeyboardKey.enter);
    expect(find.text('Create a 4-digit PIN'), findsOneWidget);
    expect(find.byType(OnScreenKeyboard), findsOneWidget);

    for (final digit in ['1', '3', '5', '7']) {
      await tester.tap(find.text(digit).last);
      await settle(tester);
    }
    await tester.tap(find.text('Save PIN'));
    await settle(tester);

    expect(repository.lastEnabled, isTrue);
    expect(repository.lastPin, '1357');
    expect(find.text('Create a 4-digit PIN'), findsNothing);
    expect(
      find.text('A PIN is required when switching to this profile.'),
      findsOneWidget,
    );
  });

  testWidgets('cancelling the PIN dialog leaves the PIN off', (tester) async {
    final repository = _FakeAuthRepository(
      profile: _savedProfile(pinEnabled: false),
    );
    await _pumpSettings(tester, repository);

    await _focusRow(tester, 'Profile PIN');
    await press(tester, LogicalKeyboardKey.enter);
    expect(find.text('Create a 4-digit PIN'), findsOneWidget);
    await press(tester, LogicalKeyboardKey.escape);

    expect(find.text('Create a 4-digit PIN'), findsNothing);
    expect(repository.lastEnabled, isNull);
  });

  testWidgets('settings can turn PIN protection off', (tester) async {
    final repository = _FakeAuthRepository(
      profile: _savedProfile(pinEnabled: true),
    );
    await _pumpSettings(tester, repository);

    await _focusRow(tester, 'Profile PIN');
    await press(tester, LogicalKeyboardKey.enter);

    expect(repository.lastEnabled, isFalse);
    expect(
      find.text('No PIN required when switching to this profile.'),
      findsOneWidget,
    );
  });

  testWidgets('settings exposes phone remote pairing and disconnect', (
    tester,
  ) async {
    final repository = _FakeAuthRepository(
      profile: _savedProfile(pinEnabled: false),
    );
    final pairingService = _FakePairingService();
    addTearDown(pairingService.dispose);
    await _pumpSettings(tester, repository, pairing: pairingService);

    expect(find.text('PHONE REMOTE'), findsOneWidget);
    await _focusRow(tester, 'Connect a phone');
    await press(tester, LogicalKeyboardKey.enter);

    expect(find.text('Phone remote'), findsOneWidget);
    expect(pairingService.lastStartMode, PhonePairingMode.remote);

    pairingService.emit(
      PairingSnapshot(
        sessionId: 'session-1',
        phase: PairingPhase.active,
        expiresAt: DateTime.now().add(const Duration(minutes: 5)),
      ),
    );
    await settle(tester);
    // The dialog releases the TV UI on connect; the status row remains.
    expect(find.text('Connected'), findsOneWidget);
    await _focusRow(tester, 'Disconnect');
    await press(tester, LogicalKeyboardKey.enter);
    expect(pairingService.stopCount, 1);
  });
}

class _FakePairingService implements PhonePairingService {
  final _updates = StreamController<PairingSnapshot?>.broadcast();
  final _commands = StreamController<RemoteCommandRequest>.broadcast();
  final _inputs = StreamController<PhoneOnboardingInput>.broadcast();
  PairingSnapshot? _snapshot;
  PhonePairingMode? lastStartMode;
  TextEntryStatus _textEntry = TextEntryStatus.inactive;
  int stopCount = 0;

  @override
  bool get isSupported => true;

  @override
  PairingSnapshot? get snapshot => _snapshot;

  @override
  Stream<PairingSnapshot?> get updates => _updates.stream;

  @override
  Stream<PhoneOnboardingInput> get onboardingInputs => _inputs.stream;

  @override
  Stream<RemoteCommandRequest> get remoteCommands => _commands.stream;

  @override
  TextEntryStatus get textEntry => _textEntry;

  @override
  void setTextEntry(TextEntryStatus status) => _textEntry = status;

  @override
  Future<PairingConnection> start({
    PhonePairingMode mode = PhonePairingMode.setup,
    PhoneRemoteTransport transport = PhoneRemoteTransport.wifiServer,
  }) async {
    lastStartMode = mode;
    final uri = Uri.parse('https://companion.test/phone/');
    return PairingConnection(
      invitation: PairingInvitation(
        sessionId: 'session-1',
        bootstrapToken: 'token',
        expiresAt: DateTime.now().add(const Duration(minutes: 3)),
      ),
      qrUri: uri,
      manualUris: [uri],
      mode: mode,
      transport: transport,
    );
  }

  @override
  PairingSnapshot approve() => _snapshot!;

  @override
  PairingSnapshot deny() => _snapshot!;

  @override
  void resolveRemoteCommand(
    RemoteCommandRequest request,
    RemoteCommandOutcome outcome,
  ) => request.complete(outcome);

  @override
  Future<void> stop() async {
    stopCount++;
  }

  @override
  Future<void> dispose() async {
    await _updates.close();
    await _commands.close();
    await _inputs.close();
  }

  void emit(PairingSnapshot? snapshot) {
    _snapshot = snapshot;
    _updates.add(snapshot);
  }
}

class _FakeAuthRepository implements AuthRepository {
  _FakeAuthRepository({required this.profile});

  SavedProfile profile;
  bool? lastEnabled;
  String? lastPin;

  @override
  Future<List<SavedProfile>> getSavedProfiles() async => [profile];

  @override
  Future<void> saveProfile({
    required AuthenticatedSession session,
    String? password,
    String? apiKey,
    String? pin,
  }) async {}

  @override
  Future<AuthenticatedSession> signIn({
    required ServerConfig serverConfig,
    required String email,
    required String password,
  }) async => _session();

  @override
  Future<AuthenticatedSession> signInWithApiKey({
    required ServerConfig serverConfig,
    required String apiKey,
  }) async => _session();

  @override
  Future<AuthenticatedSession> signInWithSavedProfile({
    required String profileId,
    String? pin,
  }) async => _session();

  @override
  Future<void> setProfilePin({
    required String profileId,
    required bool enabled,
    String? pin,
  }) async {
    lastEnabled = enabled;
    lastPin = pin;
    profile = profile.copyWith(pinEnabled: enabled);
  }

  @override
  Future<void> signOut() async {}
}

AuthenticatedSession _session() {
  const serverUrl = 'https://photos.example.com';
  return AuthenticatedSession(
    serverConfig: ServerConfig(
      rawInput: serverUrl,
      serverUrl: Uri.parse(serverUrl),
      apiUrl: Uri.parse('$serverUrl/api'),
    ),
    accessToken: 'token',
    user: const UserProfile(
      id: 'user-1',
      email: 'owner@example.com',
      name: 'Owner',
    ),
  );
}

SavedProfile _savedProfile({required bool pinEnabled}) {
  return SavedProfile(
    id: 'profile-1',
    name: 'Owner',
    email: 'owner@example.com',
    serverConfig: _session().serverConfig,
    lastUsedAt: DateTime(2026),
    pinEnabled: pinEnabled,
  );
}
