import 'package:equatable/equatable.dart';

import '../../../../core/domain/entities/authenticated_session.dart';
import '../../../../core/domain/entities/immich_auth_method.dart';
import '../../../../core/domain/entities/server_config.dart';
import '../../../../core/domain/repositories/sso_repository.dart';

enum OnboardingStep { server, authMethod, credentials, pin }

enum OnboardingStatus { idle, validatingServer, signingIn, savingProfile }

class OnboardingState extends Equatable {
  const OnboardingState({
    this.step = OnboardingStep.server,
    this.status = OnboardingStatus.idle,
    this.serverConfig,
    this.pendingSession,
    this.errorMessage,
    this.authMethod = ImmichAuthMethod.password,
    this.sso = SsoAvailability.unavailable,
  });

  final OnboardingStep step;
  final OnboardingStatus status;
  final ServerConfig? serverConfig;
  final AuthenticatedSession? pendingSession;
  final String? errorMessage;
  final ImmichAuthMethod authMethod;

  /// Whether the validated server offers single sign-on, and its label.
  final SsoAvailability sso;

  bool get isBusy => status != OnboardingStatus.idle;
  bool get hasValidatedServer => serverConfig != null;
  bool get hasPendingSession => pendingSession != null;

  OnboardingState copyWith({
    OnboardingStep? step,
    OnboardingStatus? status,
    ServerConfig? serverConfig,
    AuthenticatedSession? pendingSession,
    String? errorMessage,
    ImmichAuthMethod? authMethod,
    SsoAvailability? sso,
    bool clearServerConfig = false,
    bool clearPendingSession = false,
    bool clearError = false,
  }) {
    return OnboardingState(
      step: step ?? this.step,
      status: status ?? this.status,
      serverConfig: clearServerConfig
          ? null
          : (serverConfig ?? this.serverConfig),
      pendingSession: clearPendingSession
          ? null
          : (pendingSession ?? this.pendingSession),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      authMethod: authMethod ?? this.authMethod,
      sso: sso ?? this.sso,
    );
  }

  @override
  List<Object?> get props => [
    step,
    status,
    serverConfig,
    pendingSession,
    errorMessage,
    authMethod,
    sso.enabled,
    sso.buttonText,
  ];
}
