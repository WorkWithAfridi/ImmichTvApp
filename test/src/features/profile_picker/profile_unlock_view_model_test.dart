import 'package:flutter_test/flutter_test.dart';
import 'package:immichtv/src/core/domain/entities/authenticated_session.dart';
import 'package:immichtv/src/core/domain/repositories/auth_repository.dart';
import 'package:immichtv/src/core/errors/app_exception.dart';
import 'package:immichtv/src/features/profile_picker/presentation/view_models/profile_unlock_view_model.dart';

import '../../../support/tv_harness.dart';

void main() {
  test('unlocks with the right PIN', () async {
    final vm = ProfileUnlockViewModel(_Auth());
    addTearDown(vm.close);

    await vm.unlock('p1', pin: '2468');

    expect(vm.state.status, ProfileUnlockStatus.unlocked);
    expect(vm.state.session, isNotNull);
  });

  test('a wrong PIN shows the server message until typing again', () async {
    final vm = ProfileUnlockViewModel(_Auth());
    addTearDown(vm.close);

    await vm.unlock('p1', pin: '0000');
    expect(vm.state.status, ProfileUnlockStatus.failed);
    expect(vm.state.errorMessage, 'That PIN is not right.');

    vm.clearError();
    expect(vm.state.status, ProfileUnlockStatus.idle);
    expect(vm.state.errorMessage, isNull);
  });

  test('an unexpected failure gets a plain message', () async {
    final vm = ProfileUnlockViewModel(_Auth(crash: true));
    addTearDown(vm.close);

    await vm.unlock('p1');

    expect(vm.state.errorMessage, 'We could not open this profile right now.');
  });

  test('a second unlock while one is running is ignored', () async {
    final auth = _Auth();
    final vm = ProfileUnlockViewModel(auth);
    addTearDown(vm.close);

    final first = vm.unlock('p1', pin: '2468');
    await vm.unlock('p1', pin: '2468');
    await first;

    expect(auth.calls, 1);
  });
}

class _Auth implements AuthRepository {
  _Auth({this.crash = false});

  final bool crash;
  var calls = 0;

  @override
  Future<AuthenticatedSession> signInWithSavedProfile({
    required String profileId,
    String? pin,
  }) async {
    calls++;
    if (crash) throw StateError('storage');
    if (pin != null && pin != '2468') {
      throw const AppException('That PIN is not right.');
    }
    return demoSession();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
