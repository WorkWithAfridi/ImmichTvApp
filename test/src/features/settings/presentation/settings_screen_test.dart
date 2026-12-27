import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:immichtv/src/core/domain/entities/authenticated_session.dart';
import 'package:immichtv/src/core/domain/entities/saved_profile.dart';
import 'package:immichtv/src/core/domain/entities/server_config.dart';
import 'package:immichtv/src/core/domain/entities/user_profile.dart';
import 'package:immichtv/src/core/domain/repositories/auth_repository.dart';
import 'package:immichtv/src/features/home/presentation/home_screen.dart';
import 'package:immichtv/src/features/remote_pairing/domain/pairing_protocol.dart';
import 'package:immichtv/src/features/remote_pairing/domain/pairing_service.dart';
import 'package:immichtv/src/features/remote_pairing/domain/remote_command.dart';
import 'package:immichtv/src/features/settings/presentation/view_models/settings_view_model.dart';
import 'package:immichtv/src/core/design_system/components/on_screen_keyboard/on_screen_keyboard.dart';

void main() {
  testWidgets(
    'settings screen can turn PIN protection on with the on-screen keyboard',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());
      addTearDown(() => tester.view.resetDevicePixelRatio());

      final repository = _FakeAuthRepository(
        profile: _savedProfile(pinEnabled: false),
      );
      final session = _session();

      await tester.pumpWidget(
        RepositoryProvider<AuthRepository>.value(
          value: repository,
          child: MaterialApp(
            home: BlocProvider(
              create: (_) =>
                  SettingsViewModel(authRepository: repository, session: session),
              child: Scaffold(
                body: SettingsScreen(
                  session: session,
                  isSidebarOpen: false,
                  primaryContentFocusNode: FocusNode(),
                  menuToggleFocusNode: FocusNode(),
                  onToggleSidebar: () {},
                  onOpenSidebar: () {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('Profile PIN'), findsOneWidget);
      expect(
        find.text('No PIN required when switching to this profile.'),
        findsOneWidget,
      );

      final onFinder = find.text('On').first;
      await tester.ensureVisible(onFinder);
      await tester.tap(onFinder);
      await tester.pumpAndSettle();

      expect(find.text('Create a 4-digit PIN'), findsOneWidget);
      for (final digit in '1357'.split('')) {
        final digitFinder = find.descendant(
          of: find.byType(OnScreenKeyboard),
          matching: find.text(digit),
        );
        await tester.tap(digitFinder.first);
        await tester.pump();
      }

      final saveFinder = find.text('Save PIN');
      await tester.ensureVisible(saveFinder);
      await tester.pumpAndSettle();
      await tester.tap(saveFinder);
      await tester.pumpAndSettle();

      expect(repository.lastEnabled, isTrue);
      expect(repository.lastPin, '1357');
      expect(
        find.text('A PIN is required when switching to this profile.'),
        findsOneWidget,
      );
    },
  );

  testWidgets('arrow keys focus the PIN pills and enter activates them', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());
    addTearDown(() => tester.view.resetDevicePixelRatio());

    final repository = _FakeAuthRepository(
      profile: _savedProfile(pinEnabled: false),
    );
    final session = _session();

    await tester.pumpWidget(
      RepositoryProvider<AuthRepository>.value(
        value: repository,
        child: MaterialApp(
          home: BlocProvider(
            create: (_) =>
                SettingsViewModel(authRepository: repository, session: session),
            child: Scaffold(
              body: SettingsScreen(
                session: session,
                isSidebarOpen: false,
                primaryContentFocusNode: FocusNode(),
                menuToggleFocusNode: FocusNode(),
                onToggleSidebar: () {},
                onOpenSidebar: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // The initially focused pill is "Off" (PIN disabled). Move right to "On".
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(find.text('Create a 4-digit PIN'), findsOneWidget);

    // Arrow left from the focused "Save PIN" chip returns to "Cancel".
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(find.text('Create a 4-digit PIN'), findsNothing);
    expect(repository.lastEnabled, isNull);
  });

  testWidgets('settings screen can turn PIN protection off', (tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());
    addTearDown(() => tester.view.resetDevicePixelRatio());

    final repository = _FakeAuthRepository(
      profile: _savedProfile(pinEnabled: true),
    );
    final session = _session();

    await tester.pumpWidget(
      RepositoryProvider<AuthRepository>.value(
        value: repository,
        child: MaterialApp(
          home: BlocProvider(
            create: (_) =>
                SettingsViewModel(authRepository: repository, session: session),
            child: Scaffold(
              body: SettingsScreen(
                session: session,
                isSidebarOpen: false,
                primaryContentFocusNode: FocusNode(),
                menuToggleFocusNode: FocusNode(),
                onToggleSidebar: () {},
                onOpenSidebar: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final offFinder = find.text('Off').first;
    await tester.ensureVisible(offFinder);
    await tester.tap(offFinder);
    await tester.pumpAndSettle();

    expect(repository.lastEnabled, isFalse);
    expect(
      find.text('No PIN required when switching to this profile.'),
      findsOneWidget,
    );
  });

  testWidgets('settings exposes phone remote pairing and disconnect', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());
    addTearDown(() => tester.view.resetDevicePixelRatio());

    final repository = _FakeAuthRepository(
      profile: _savedProfile(pinEnabled: false),
    );
    final session = _session();
    final pairingService = _FakePairingService();
    addTearDown(pairingService.dispose);

    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider<AuthRepository>.value(value: repository),
          RepositoryProvider<PhonePairingService>.value(value: pairingService),
        ],
        child: MaterialApp(
          home: BlocProvider(
            create: (_) =>
                SettingsViewModel(authRepository: repository, session: session),
            child: Scaffold(
              body: SettingsScreen(
                session: session,
                isSidebarOpen: false,
                primaryContentFocusNode: FocusNode(),
                menuToggleFocusNode: FocusNode(),
                onToggleSidebar: () {},
                onOpenSidebar: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('PHONE REMOTE'), findsOneWidget);
    final pairButton = find.text('Connect a phone');
    await tester.ensureVisible(pairButton);
    await tester.tap(pairButton);
    await tester.pumpAndSettle();

    expect(find.text('Phone remote'), findsOneWidget);
    expect(pairingService.lastStartMode, PhonePairingMode.remote);

    pairingService.emit(
      PairingSnapshot(
        sessionId: 'session-1',
        phase: PairingPhase.active,
        expiresAt: DateTime.now().add(const Duration(minutes: 5)),
      ),
    );
    await tester.pumpAndSettle();
    // The dialog releases the TV UI on connect; the status control remains.
    expect(find.text('Connected'), findsOneWidget);
    final disconnect = find.text('Disconnect');
    await tester.ensureVisible(disconnect);
    await tester.tap(disconnect);
    await tester.pumpAndSettle();
    expect(pairingService.stopCount, 1);
  });

  testWidgets('arrow keys move focus to the phone connection button', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());
    addTearDown(() => tester.view.resetDevicePixelRatio());

    final repository = _FakeAuthRepository(
      profile: _savedProfile(pinEnabled: false),
    );
    final session = _session();
    final pairingService = _FakePairingService();
    addTearDown(pairingService.dispose);
    final contentFocus = FocusNode(debugLabel: 'content');
    addTearDown(contentFocus.dispose);

    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider<AuthRepository>.value(value: repository),
          RepositoryProvider<PhonePairingService>.value(value: pairingService),
        ],
        child: MaterialApp(
          home: BlocProvider(
            create: (_) =>
                SettingsViewModel(authRepository: repository, session: session),
            child: Scaffold(
              body: SettingsScreen(
                session: session,
                isSidebarOpen: false,
                primaryContentFocusNode: contentFocus,
                menuToggleFocusNode: FocusNode(),
                onToggleSidebar: () {},
                onOpenSidebar: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    contentFocus.requestFocus();
    await tester.pump();
    for (var i = 0; i < 3; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
    }
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      contains('settings.remote.connect'),
      reason: 'focus: ${FocusManager.instance.primaryFocus?.debugLabel}',
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      contains('settings.hls.off'),
      reason: 'focus: ${FocusManager.instance.primaryFocus?.debugLabel}',
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      contains('settings.hls.on'),
      reason: 'focus: ${FocusManager.instance.primaryFocus?.debugLabel}',
    );
  });
}

class _FakePairingService implements PhonePairingService {
  final _updates = StreamController<PairingSnapshot?>.broadcast();
  final _commands = StreamController<RemoteCommandRequest>.broadcast();
  final _inputs = StreamController<PhoneOnboardingInput>.broadcast();
  PairingSnapshot? _snapshot;
  PhonePairingMode? lastStartMode;
  bool _textEntryActive = false;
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
  bool get isTextEntryActive => _textEntryActive;

  @override
  void setTextEntryActive(bool active) => _textEntryActive = active;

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
