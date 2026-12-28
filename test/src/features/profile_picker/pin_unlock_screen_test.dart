import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:immichtv/src/core/domain/entities/authenticated_session.dart';
import 'package:immichtv/src/core/domain/entities/saved_profile.dart';
import 'package:immichtv/src/core/domain/entities/server_config.dart';
import 'package:immichtv/src/core/domain/repositories/auth_repository.dart';
import 'package:immichtv/src/core/errors/app_exception.dart';
import 'package:immichtv/src/features/profile_picker/presentation/widgets/pin_unlock_screen.dart';

import '../../../support/tv_harness.dart';

void main() {
  final profile = SavedProfile(
    id: 'living-room',
    name: 'Living Room',
    email: 'family@example.com',
    serverConfig: ServerConfig(
      rawInput: 'https://photos.example.com',
      serverUrl: Uri.parse('https://photos.example.com'),
      apiUrl: Uri.parse('https://photos.example.com/api'),
    ),
    lastUsedAt: DateTime(2026),
  );

  Future<_PinAuth> pumpPin(WidgetTester tester) async {
    final auth = _PinAuth();
    await pumpTv(
      tester,
      Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () async {
                final session = await Navigator.of(context).push(
                  MaterialPageRoute<AuthenticatedSession>(
                    builder: (_) => PinUnlockScreen(profile: profile),
                  ),
                );
                auth.unlocked = session;
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
      providers: libraryProviders(auth: auth),
    );
    await tester.tap(find.text('open'));
    await settle(tester);
    return auth;
  }

  Future<void> typeDigits(WidgetTester tester, String digits) async {
    for (final digit in digits.split('')) {
      await tester.sendKeyEvent(
        LogicalKeyboardKey(LogicalKeyboardKey.digit0.keyId + int.parse(digit)),
      );
    }
    await settle(tester);
  }

  testWidgets('the remote number keys enter and submit the PIN', (
    tester,
  ) async {
    final auth = await pumpPin(tester);
    expect(find.text('Enter your 4-digit PIN'), findsOneWidget);

    await typeDigits(tester, '2468');

    expect(auth.pins, ['2468']);
    expect(auth.unlocked, isNotNull);
    expect(find.byType(PinUnlockScreen), findsNothing);
    await endTv(tester);
  });

  testWidgets('Backspace removes a digit before the PIN is complete', (
    tester,
  ) async {
    final auth = await pumpPin(tester);

    await typeDigits(tester, '13');
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await typeDigits(tester, '579');

    expect(auth.pins, ['1579']);
    await endTv(tester);
  });

  testWidgets('a wrong PIN clears the slots and can be retyped', (
    tester,
  ) async {
    final auth = await pumpPin(tester);

    await typeDigits(tester, '0000');
    expect(find.text('That PIN is not right.'), findsOneWidget);
    expect(find.byType(PinUnlockScreen), findsOneWidget);

    await typeDigits(tester, '2468');
    expect(auth.pins, ['0000', '2468']);
    expect(auth.unlocked, isNotNull);
    await endTv(tester);
  });
}

class _PinAuth implements AuthRepository {
  final pins = <String>[];
  AuthenticatedSession? unlocked;

  @override
  Future<AuthenticatedSession> signInWithSavedProfile({
    required String profileId,
    String? pin,
  }) async {
    pins.add(pin ?? '');
    if (pin != '2468') throw const AppException('That PIN is not right.');
    return demoSession();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
