import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../../core/domain/entities/authenticated_session.dart';
import '../../../../core/domain/entities/immich_auth_method.dart';
import '../../../../core/domain/repositories/auth_repository.dart';
import '../../../../core/domain/repositories/server_repository.dart';
import '../../../../core/domain/repositories/sso_repository.dart';
import 'onboarding_state.dart';

class OnboardingViewModel extends Cubit<OnboardingState> {
  OnboardingViewModel({
    required AuthRepository authRepository,
    required ServerRepository serverRepository,
    SsoRepository? ssoRepository,
  }) : _authRepository = authRepository,
       _serverRepository = serverRepository,
       _ssoRepository = ssoRepository,
       super(const OnboardingState());

  final AuthRepository _authRepository;
  final ServerRepository _serverRepository;
  final SsoRepository? _ssoRepository;

  Future<void> validateServer(String rawUrl) async {
    emit(
      state.copyWith(
        status: OnboardingStatus.validatingServer,
        clearError: true,
      ),
    );

    try {
      final result = await _serverRepository.validateServer(rawUrl);
      final sso =
          await _ssoRepository?.availability(result.serverConfig) ??
          SsoAvailability.unavailable;
      emit(
        state.copyWith(
          step: OnboardingStep.authMethod,
          status: OnboardingStatus.idle,
          serverConfig: result.serverConfig,
          sso: sso,
          clearError: true,
        ),
      );
    } catch (error) {
      emit(
        state.copyWith(
          status: OnboardingStatus.idle,
          errorMessage: error is AppException
              ? error.message
              : 'We could not validate that server right now.',
        ),
      );
    }
  }

  Future<AuthenticatedSession?> signIn({
    required String email,
    required String password,
  }) async {
    final serverConfig = state.serverConfig;
    if (serverConfig == null) {
      emit(
        state.copyWith(errorMessage: 'Validate your server before signing in.'),
      );
      return null;
    }

    emit(state.copyWith(status: OnboardingStatus.signingIn, clearError: true));

    try {
      final session = await _authRepository.signIn(
        serverConfig: serverConfig,
        email: email,
        password: password,
      );
      emit(
        state.copyWith(
          step: OnboardingStep.pin,
          status: OnboardingStatus.idle,
          pendingSession: session,
          clearError: true,
        ),
      );
      return session;
    } catch (error) {
      emit(
        state.copyWith(
          status: OnboardingStatus.idle,
          errorMessage: error is AppException
              ? error.message
              : 'We could not complete sign-in right now.',
        ),
      );
      return null;
    }
  }

  Future<AuthenticatedSession?> signInWithApiKey({
    required String apiKey,
  }) async {
    final serverConfig = state.serverConfig;
    if (serverConfig == null) {
      emit(
        state.copyWith(errorMessage: 'Validate your server before signing in.'),
      );
      return null;
    }

    emit(state.copyWith(status: OnboardingStatus.signingIn, clearError: true));

    try {
      final session = await _authRepository.signInWithApiKey(
        serverConfig: serverConfig,
        apiKey: apiKey,
      );
      emit(
        state.copyWith(
          step: OnboardingStep.pin,
          status: OnboardingStatus.idle,
          pendingSession: session,
          clearError: true,
        ),
      );
      return session;
    } catch (error) {
      emit(
        state.copyWith(
          status: OnboardingStatus.idle,
          errorMessage: error is AppException
              ? error.message
              : 'We could not verify that API key right now.',
        ),
      );
      return null;
    }
  }

  /// Starts single sign-on: returns the identity provider's page to open, or
  /// null with [OnboardingState.errorMessage] set.
  Future<SsoAttempt?> startSso() async {
    final serverConfig = state.serverConfig;
    final repository = _ssoRepository;
    if (serverConfig == null || repository == null) return null;
    emit(state.copyWith(status: OnboardingStatus.signingIn, clearError: true));
    try {
      return await repository.start(serverConfig);
    } catch (error) {
      emit(
        state.copyWith(
          status: OnboardingStatus.idle,
          errorMessage: error is AppException
              ? error.message
              : "Couldn't start the sign-in right now.",
        ),
      );
      return null;
    }
  }

  /// Completes single sign-on with the page the provider returned to.
  Future<AuthenticatedSession?> finishSso(
    SsoAttempt attempt,
    Uri callback,
  ) async {
    final repository = _ssoRepository;
    if (repository == null) return null;
    emit(state.copyWith(status: OnboardingStatus.signingIn, clearError: true));
    try {
      final session = await repository.finish(attempt, callback);
      emit(
        state.copyWith(
          step: OnboardingStep.pin,
          status: OnboardingStatus.idle,
          authMethod: ImmichAuthMethod.apiKey,
          pendingSession: session,
          clearError: true,
        ),
      );
      return session;
    } catch (error) {
      emit(
        state.copyWith(
          status: OnboardingStatus.idle,
          errorMessage: error is AppException
              ? error.message
              : "Couldn't finish the sign-in right now.",
        ),
      );
      return null;
    }
  }

  /// The sign-in page was closed before it finished.
  void cancelSso() {
    if (state.status == OnboardingStatus.signingIn) {
      emit(state.copyWith(status: OnboardingStatus.idle));
    }
  }

  void selectAuthMethod(ImmichAuthMethod authMethod) {
    emit(
      state.copyWith(
        step: OnboardingStep.credentials,
        authMethod: authMethod,
        clearPendingSession: true,
        clearError: true,
      ),
    );
  }

  void returnToAuthMethodStep() {
    emit(
      state.copyWith(
        step: OnboardingStep.authMethod,
        status: OnboardingStatus.idle,
        clearPendingSession: true,
        clearError: true,
      ),
    );
  }

  void returnToServerStep() {
    emit(
      state.copyWith(
        step: OnboardingStep.server,
        status: OnboardingStatus.idle,
        clearPendingSession: true,
        clearError: true,
      ),
    );
  }

  void returnToCredentialsStep() {
    emit(
      state.copyWith(
        step: OnboardingStep.credentials,
        status: OnboardingStatus.idle,
        clearError: true,
      ),
    );
  }

  /// Saves the signed-in account as a profile on this device. Only the
  /// secret for the method used is kept. Returns a message to show when it
  /// could not be saved.
  Future<String?> saveProfile({
    required AuthenticatedSession session,
    required String password,
    required String apiKey,
    String? pin,
  }) async {
    try {
      await _authRepository.saveProfile(
        session: session,
        password: session.authMethod == ImmichAuthMethod.password
            ? password
            : null,
        // An API-key session's token is the key itself, whether it was typed
        // or created by single sign-on.
        apiKey: session.authMethod == ImmichAuthMethod.apiKey
            ? session.accessToken
            : null,
        pin: pin,
      );
      return null;
    } catch (error) {
      return error is AppException
          ? error.message
          : error.toString().replaceFirst('Exception: ', '');
    }
  }
}
