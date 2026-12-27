import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/domain/entities/authenticated_session.dart';
import '../../../../core/domain/entities/saved_profile.dart';
import '../../../../core/domain/repositories/auth_repository.dart';
import 'app_flow_state.dart';

class AppFlowViewModel extends Cubit<AppFlowState> {
  static const _minimumBootstrapDuration = Duration(milliseconds: 1500);

  AppFlowViewModel(this._authRepository)
    : super(const AppFlowState.bootstrap());

  final AuthRepository _authRepository;

  Future<void> initialize() async {
    final startedAt = DateTime.now();
    final profiles = await _authRepository.getSavedProfiles();
    final elapsed = DateTime.now().difference(startedAt);
    final remainingDelay = _minimumBootstrapDuration - elapsed;
    if (!remainingDelay.isNegative) {
      await Future<void>.delayed(remainingDelay);
    }
    if (profiles.isEmpty) {
      emit(const AppFlowState.onboarding());
      return;
    }

    emit(AppFlowState.profilePicker(profiles));
  }

  Future<void> completeSignIn(AuthenticatedSession session) async {
    emit(AppFlowState.home(session, profiles: await _loadProfilesOrFallback()));
  }

  void showOnboarding() {
    emit(AppFlowState.onboarding(profiles: state.profiles));
  }

  /// Reloads the saved profiles first: a PIN turned on or off since sign-in
  /// must decide whether the picker asks for it.
  Future<void> showProfilePicker() async {
    emit(AppFlowState.profilePicker(await _loadProfilesOrFallback()));
  }

  Future<void> refreshProfiles() async {
    final profiles = await _authRepository.getSavedProfiles();
    if (profiles.isEmpty) {
      emit(const AppFlowState.onboarding());
      return;
    }

    emit(AppFlowState.profilePicker(profiles));
  }

  Future<void> signOut() async {
    await _authRepository.signOut();
    await refreshProfiles();
  }

  Future<List<SavedProfile>> _loadProfilesOrFallback() async {
    try {
      return await _authRepository.getSavedProfiles();
    } catch (_) {
      return state.profiles;
    }
  }
}
