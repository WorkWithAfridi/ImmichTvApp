import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/domain/entities/authenticated_session.dart';
import '../../../../core/domain/repositories/auth_repository.dart';
import '../../../../core/errors/app_exception.dart';

enum ProfileUnlockStatus { idle, unlocking, unlocked, failed }

class ProfileUnlockState extends Equatable {
  const ProfileUnlockState({
    this.status = ProfileUnlockStatus.idle,
    this.session,
    this.errorMessage,
  });

  final ProfileUnlockStatus status;

  /// Set once [status] is [ProfileUnlockStatus.unlocked].
  final AuthenticatedSession? session;
  final String? errorMessage;

  bool get isUnlocking => status == ProfileUnlockStatus.unlocking;

  @override
  List<Object?> get props => [status, session, errorMessage];
}

/// Opens a saved profile, with its PIN when it has one. The screen decides
/// what an unlocked session leads to: the picker completes sign-in, the PIN
/// screen returns it to the picker.
class ProfileUnlockViewModel extends Cubit<ProfileUnlockState> {
  ProfileUnlockViewModel(this._authRepository)
    : super(const ProfileUnlockState());

  final AuthRepository _authRepository;

  Future<void> unlock(String profileId, {String? pin}) async {
    if (state.isUnlocking) return;
    emit(const ProfileUnlockState(status: ProfileUnlockStatus.unlocking));
    try {
      final session = await _authRepository.signInWithSavedProfile(
        profileId: profileId,
        pin: pin,
      );
      if (isClosed) return;
      emit(
        ProfileUnlockState(
          status: ProfileUnlockStatus.unlocked,
          session: session,
        ),
      );
    } catch (error) {
      if (isClosed) return;
      emit(
        ProfileUnlockState(
          status: ProfileUnlockStatus.failed,
          errorMessage: error is AppException
              ? error.message
              : pin == null
              ? 'We could not open this profile right now.'
              : 'We could not unlock that profile right now.',
        ),
      );
    }
  }

  /// Clears a shown error, e.g. once the user starts typing again.
  void clearError() {
    if (state.status == ProfileUnlockStatus.failed) {
      emit(const ProfileUnlockState());
    }
  }
}
