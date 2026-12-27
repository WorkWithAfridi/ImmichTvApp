import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/config/demo_mode.dart';
import '../../../core/config/app_environment.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/domain/entities/authenticated_session.dart';
import '../../../core/domain/entities/immich_auth_method.dart';
import '../../../core/domain/repositories/auth_repository.dart';
import '../../../core/domain/repositories/server_repository.dart';
import '../../../core/design_system/foundations/app_scale.dart';
import '../../app_flow/presentation/view_models/app_flow_view_model.dart';
import 'view_models/onboarding_view_model.dart';
import 'view_models/onboarding_state.dart';
import 'widgets/onboarding_form.dart';
import 'widgets/onboarding_input_method.dart';
import 'widgets/onboarding_input_selector.dart';
import 'widgets/onboarding_shell.dart';
import '../../remote_pairing/domain/pairing_service.dart';
import '../../remote_pairing/domain/pairing_protocol.dart';
import '../../remote_pairing/presentation/phone_pairing_dialog.dart';

class OnboardingFlow extends StatefulWidget {
  const OnboardingFlow({super.key});

  @override
  State<OnboardingFlow> createState() => _OnboardingFlowState();
}

class _OnboardingFlowState extends State<OnboardingFlow> {
  final _serverController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _apiKeyController = TextEditingController();
  final _pinController = TextEditingController();
  final _confirmPinController = TextEditingController();
  final _serverFieldFocusNode = FocusNode(debugLabel: 'serverField');
  final _passwordAuthMethodFocusNode = FocusNode(
    debugLabel: 'passwordAuthMethod',
  );
  final _apiKeyAuthMethodFocusNode = FocusNode(debugLabel: 'apiKeyAuthMethod');
  final _emailFieldFocusNode = FocusNode(debugLabel: 'emailField');
  final _passwordFieldFocusNode = FocusNode(debugLabel: 'passwordField');
  final _apiKeyFieldFocusNode = FocusNode(debugLabel: 'apiKeyField');
  final _apiKeyPasteFocusNode = FocusNode(debugLabel: 'apiKeyPaste');
  final _serverKeyboardFocusNode = FocusNode(debugLabel: 'serverKeyboard');
  final _emailKeyboardFocusNode = FocusNode(debugLabel: 'emailKeyboard');
  final _passwordKeyboardFocusNode = FocusNode(debugLabel: 'passwordKeyboard');
  final _apiKeyKeyboardFocusNode = FocusNode(debugLabel: 'apiKeyKeyboard');
  final _pinKeyboardFocusNode = FocusNode(debugLabel: 'pinKeyboard');
  final _confirmPinKeyboardFocusNode = FocusNode(
    debugLabel: 'confirmPinKeyboard',
  );
  final _tvInputMethodFocusNode = FocusNode(debugLabel: 'inputMethod.tv');
  final _nativeInputMethodFocusNode = FocusNode(
    debugLabel: 'inputMethod.native',
  );
  final _phoneInputMethodFocusNode = FocusNode(debugLabel: 'inputMethod.phone');
  final _backToInputSelectorFocusNode = FocusNode(
    debugLabel: 'backToInputSelector',
  );
  late final List<TextEditingController> _pinDigitControllers;
  late final List<TextEditingController> _confirmPinDigitControllers;
  late final List<FocusNode> _pinDigitFocusNodes;
  late final List<FocusNode> _confirmPinDigitFocusNodes;
  bool _isConfirmingPin = false;
  bool _hasSelectedInputMethod = false;
  bool _hasInitializedInputMethod = false;
  OnboardingKeyboardField? _activeKeyboardField =
      OnboardingKeyboardField.server;
  OnboardingInputMethod _inputMethod = OnboardingInputMethod.tvKeyboard;

  FocusNode get _pinFieldFocusNode => _pinDigitFocusNodes.first;
  FocusNode get _confirmPinFieldFocusNode => _confirmPinDigitFocusNodes.first;

  @override
  void initState() {
    super.initState();
    if (kDebugMode) {
      _serverController.text = DemoMode.serverUrl;
      _emailController.text = DemoMode.email;
      _passwordController.text = DemoMode.password;
      _apiKeyController.text = 'demo-api-key';
    }
    _pinDigitControllers = List.generate(4, (_) => TextEditingController());
    _confirmPinDigitControllers = List.generate(
      4,
      (_) => TextEditingController(),
    );
    _pinDigitFocusNodes = List.generate(
      4,
      (index) => FocusNode(debugLabel: 'pinField.$index'),
    );
    _confirmPinDigitFocusNodes = List.generate(
      4,
      (index) => FocusNode(debugLabel: 'confirmPinField.$index'),
    );
    _serverFieldFocusNode.addListener(_handleKeyboardFocusChange);
    _emailFieldFocusNode.addListener(_handleKeyboardFocusChange);
    _passwordFieldFocusNode.addListener(_handleKeyboardFocusChange);
    _apiKeyFieldFocusNode.addListener(_handleKeyboardFocusChange);
    _pinFieldFocusNode.addListener(_handleKeyboardFocusChange);
    _confirmPinFieldFocusNode.addListener(_handleKeyboardFocusChange);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_hasInitializedInputMethod) {
      return;
    }

    _hasInitializedInputMethod = true;
    _inputMethod = _defaultInputMethodFor(context);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _focusNodeForInputMethod(_inputMethod).requestFocus();
    });
  }

  @override
  void dispose() {
    _serverFieldFocusNode.removeListener(_handleKeyboardFocusChange);
    _emailFieldFocusNode.removeListener(_handleKeyboardFocusChange);
    _passwordFieldFocusNode.removeListener(_handleKeyboardFocusChange);
    _apiKeyFieldFocusNode.removeListener(_handleKeyboardFocusChange);
    _pinFieldFocusNode.removeListener(_handleKeyboardFocusChange);
    _confirmPinFieldFocusNode.removeListener(_handleKeyboardFocusChange);
    _serverController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _apiKeyController.dispose();
    _pinController.dispose();
    _confirmPinController.dispose();
    for (final controller in _pinDigitControllers) {
      controller.dispose();
    }
    for (final controller in _confirmPinDigitControllers) {
      controller.dispose();
    }
    _serverFieldFocusNode.dispose();
    _passwordAuthMethodFocusNode.dispose();
    _apiKeyAuthMethodFocusNode.dispose();
    _emailFieldFocusNode.dispose();
    _passwordFieldFocusNode.dispose();
    _apiKeyFieldFocusNode.dispose();
    _apiKeyPasteFocusNode.dispose();
    _serverKeyboardFocusNode.dispose();
    _emailKeyboardFocusNode.dispose();
    _passwordKeyboardFocusNode.dispose();
    _apiKeyKeyboardFocusNode.dispose();
    _pinKeyboardFocusNode.dispose();
    _confirmPinKeyboardFocusNode.dispose();
    _tvInputMethodFocusNode.dispose();
    _nativeInputMethodFocusNode.dispose();
    _phoneInputMethodFocusNode.dispose();
    _backToInputSelectorFocusNode.dispose();
    for (final focusNode in _pinDigitFocusNodes) {
      focusNode.dispose();
    }
    for (final focusNode in _confirmPinDigitFocusNodes) {
      focusNode.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => OnboardingViewModel(
        authRepository: context.read<AuthRepository>(),
        serverRepository: context.read<ServerRepository>(),
      ),
      child: BlocListener<OnboardingViewModel, OnboardingState>(
        listenWhen: (previous, current) => previous.step != current.step,
        listener: (context, state) {
          if (state.step == OnboardingStep.pin) {
            _resetPinSetup();
          }
          final targetFocusNode = switch (state.step) {
            OnboardingStep.server => _serverFieldFocusNode,
            OnboardingStep.authMethod => _passwordAuthMethodFocusNode,
            OnboardingStep.credentials => switch (state.authMethod) {
              ImmichAuthMethod.password => _emailFieldFocusNode,
              ImmichAuthMethod.apiKey => _apiKeyFieldFocusNode,
            },
            OnboardingStep.pin =>
              _isConfirmingPin ? _confirmPinFieldFocusNode : _pinFieldFocusNode,
          };
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              targetFocusNode.requestFocus();
            }
          });
        },
        child: BlocBuilder<OnboardingViewModel, OnboardingState>(
          builder: (context, state) {
            final useMockServices = context
                .read<AppEnvironment>()
                .useMockServices;
            final isTvLayout = AppScale.of(context).isTvLayout;

            return PopScope(
              canPop: false,
              onPopInvokedWithResult: (didPop, _) {
                if (!didPop) _handleBack(context, state);
              },
              child: OnboardingShell(
                child: !_hasSelectedInputMethod
                    ? OnboardingInputSelector(
                        theme: Theme.of(context),
                        selectedMethod: _inputMethod,
                        isTvLayout: isTvLayout,
                        tvFocusNode: _tvInputMethodFocusNode,
                        nativeFocusNode: _nativeInputMethodFocusNode,
                        phoneFocusNode: _phoneInputMethodFocusNode,
                        onMethodSelected: (method) =>
                            _handleInitialInputMethodSelected(context, method),
                        onPhoneSetup: () => _showPhoneSetup(context),
                      )
                    : OnboardingForm(
                        theme: Theme.of(context),
                        state: state,
                        isTvLayout: isTvLayout,
                        useMockServices: useMockServices,
                        serverController: _serverController,
                        emailController: _emailController,
                        passwordController: _passwordController,
                        apiKeyController: _apiKeyController,
                        pinController: _pinController,
                        confirmPinController: _confirmPinController,
                        pinDigitControllers: _pinDigitControllers,
                        confirmPinDigitControllers: _confirmPinDigitControllers,
                        pinDigitFocusNodes: _pinDigitFocusNodes,
                        confirmPinDigitFocusNodes: _confirmPinDigitFocusNodes,
                        serverFieldFocusNode: _serverFieldFocusNode,
                        passwordAuthMethodFocusNode:
                            _passwordAuthMethodFocusNode,
                        apiKeyAuthMethodFocusNode: _apiKeyAuthMethodFocusNode,
                        emailFieldFocusNode: _emailFieldFocusNode,
                        passwordFieldFocusNode: _passwordFieldFocusNode,
                        apiKeyFieldFocusNode: _apiKeyFieldFocusNode,
                        apiKeyPasteFocusNode: _apiKeyPasteFocusNode,
                        pinFieldFocusNode: _pinFieldFocusNode,
                        confirmPinFieldFocusNode: _confirmPinFieldFocusNode,
                        serverKeyboardFocusNode: _serverKeyboardFocusNode,
                        emailKeyboardFocusNode: _emailKeyboardFocusNode,
                        passwordKeyboardFocusNode: _passwordKeyboardFocusNode,
                        apiKeyKeyboardFocusNode: _apiKeyKeyboardFocusNode,
                        pinKeyboardFocusNode: _pinKeyboardFocusNode,
                        confirmPinKeyboardFocusNode:
                            _confirmPinKeyboardFocusNode,
                        backToInputSelectorFocusNode:
                            _backToInputSelectorFocusNode,
                        isConfirmingPin: _isConfirmingPin,
                        activeKeyboardField: _activeKeyboardField,
                        inputMethod: _inputMethod,
                        onAuthMethodChanged: (authMethod) =>
                            _handleAuthMethodChanged(context, authMethod),
                        onEmailNext: _focusPasswordField,
                        onPrimaryAction: () =>
                            _handlePrimaryAction(context, state),
                        onSkipPin: () => _handleSkipPin(context, state),
                        onBackToInputSelector: _handleBackToInputSelector,
                      ),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _showPhoneSetup(BuildContext context) async {
    // The service is owned by the app shell so an approved setup session can
    // continue as a remote session after sign-in.
    final service = context.read<PhonePairingService>();
    final onboardingViewModel = context.read<OnboardingViewModel>();
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PhonePairingDialog(
        service: service,
        mode: PhonePairingMode.setup,
        onInputReceived: (input) async {
          // Phone setup can be started from the input-method selector as well
          // as from the form, so make sure the form is actually shown once the
          // phone has delivered the details.
          if (!_hasSelectedInputMethod && mounted) {
            setState(() => _hasSelectedInputMethod = true);
          }
          await _applyPhoneOnboardingInput(onboardingViewModel, input);
        },
      ),
    );
  }

  Future<void> _applyPhoneOnboardingInput(
    OnboardingViewModel onboardingViewModel,
    PhoneOnboardingInput input,
  ) async {
    final authMethod = input.authMethod == 'apiKey'
        ? ImmichAuthMethod.apiKey
        : ImmichAuthMethod.password;
    _serverController.text = input.serverUrl;
    _emailController.text = input.email ?? '';
    _passwordController.text = input.password ?? '';
    _apiKeyController.text = input.apiKey ?? '';

    await onboardingViewModel.validateServer(input.serverUrl);
    if (!mounted) return;

    if (onboardingViewModel.state.step == OnboardingStep.authMethod &&
        onboardingViewModel.state.serverConfig != null) {
      onboardingViewModel.selectAuthMethod(authMethod);
      setState(() {
        _activeKeyboardField = authMethod == ImmichAuthMethod.apiKey
            ? OnboardingKeyboardField.apiKey
            : OnboardingKeyboardField.email;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          (authMethod == ImmichAuthMethod.apiKey
                  ? _apiKeyFieldFocusNode
                  : _emailFieldFocusNode)
              .requestFocus();
        }
      });
    }
  }

  Future<void> _handlePrimaryAction(
    BuildContext context,
    OnboardingState state,
  ) async {
    final onboardingViewModel = context.read<OnboardingViewModel>();
    final messenger = ScaffoldMessenger.of(context);

    if (state.step == OnboardingStep.server) {
      await onboardingViewModel.validateServer(_serverController.text);
      return;
    }

    if (state.step == OnboardingStep.authMethod) {
      onboardingViewModel.selectAuthMethod(state.authMethod);
      return;
    }

    if (state.step == OnboardingStep.credentials) {
      switch (state.authMethod) {
        case ImmichAuthMethod.password:
          await onboardingViewModel.signIn(
            email: _emailController.text.trim(),
            password: _passwordController.text,
          );
        case ImmichAuthMethod.apiKey:
          await onboardingViewModel.signInWithApiKey(
            apiKey: _apiKeyController.text.trim(),
          );
      }
      return;
    }

    final session = state.pendingSession;
    if (session == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Sign in before setting up a PIN.')),
      );
      return;
    }

    final pin = _currentPinValue(
      controller: _pinController,
      digitControllers: _pinDigitControllers,
    );
    if (!_isConfirmingPin) {
      if (!RegExp(r'^\d{4}$').hasMatch(pin)) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Enter a 4-digit PIN to continue.')),
        );
        _focusFirstIncomplete(_pinDigitControllers, _pinDigitFocusNodes);
        return;
      }

      _pinController.text = pin;
      setState(() {
        _isConfirmingPin = true;
        for (final controller in _confirmPinDigitControllers) {
          controller.clear();
        }
        _confirmPinController.clear();
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _confirmPinFieldFocusNode.requestFocus();
        }
      });
      return;
    }

    final confirmedPin = _currentPinValue(
      controller: _confirmPinController,
      digitControllers: _confirmPinDigitControllers,
    );
    _confirmPinController.text = confirmedPin;
    if (!RegExp(r'^\d{4}$').hasMatch(pin)) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Enter a 4-digit PIN to save this profile.'),
        ),
      );
      _pinFieldFocusNode.requestFocus();
      return;
    }

    if (pin != confirmedPin) {
      for (final controller in _confirmPinDigitControllers) {
        controller.clear();
      }
      _confirmPinController.clear();
      messenger.showSnackBar(
        const SnackBar(content: Text('The PIN confirmation did not match.')),
      );
      _confirmPinFieldFocusNode.requestFocus();
      return;
    }

    await _saveProfileAndContinue(context, session, pin: pin);
  }

  Future<void> _handleSkipPin(
    BuildContext context,
    OnboardingState state,
  ) async {
    final session = state.pendingSession;
    if (session == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in before setting up a PIN.')),
      );
      return;
    }
    await _saveProfileAndContinue(context, session, pin: null);
  }

  Future<void> _saveProfileAndContinue(
    BuildContext context,
    AuthenticatedSession session, {
    required String? pin,
  }) async {
    final authRepository = context.read<AuthRepository>();
    final appFlowViewModel = context.read<AppFlowViewModel>();
    final messenger = ScaffoldMessenger.of(context);

    try {
      await authRepository.saveProfile(
        session: session,
        password: session.authMethod == ImmichAuthMethod.password
            ? _passwordController.text
            : null,
        apiKey: session.authMethod == ImmichAuthMethod.apiKey
            ? _apiKeyController.text.trim()
            : null,
        pin: pin,
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      final rawMessage = error is AppException
          ? error.message
          : error.toString().replaceFirst('Exception: ', '');
      messenger.showSnackBar(SnackBar(content: Text(rawMessage)));
      return;
    }

    await appFlowViewModel.completeSignIn(session);
  }

  String _joinDigits(List<TextEditingController> controllers) =>
      controllers.map((controller) => controller.text).join();

  String _currentPinValue({
    required TextEditingController controller,
    required List<TextEditingController> digitControllers,
  }) {
    final controllerValue = controller.text.trim();
    if (controllerValue.isNotEmpty) {
      return controllerValue;
    }
    return _joinDigits(digitControllers);
  }

  void _focusFirstIncomplete(
    List<TextEditingController> controllers,
    List<FocusNode> focusNodes,
  ) {
    for (var i = 0; i < controllers.length; i++) {
      if (controllers[i].text.isEmpty) {
        focusNodes[i].requestFocus();
        return;
      }
    }
    focusNodes.first.requestFocus();
  }

  void _resetPinSetup() {
    _pinController.clear();
    _confirmPinController.clear();
    for (final controller in _pinDigitControllers) {
      controller.clear();
    }
    for (final controller in _confirmPinDigitControllers) {
      controller.clear();
    }
    _isConfirmingPin = false;
    _activeKeyboardField = OnboardingKeyboardField.pin;
  }

  void _handleKeyboardFocusChange() {
    final nextField = _focusedKeyboardField;
    if (nextField == null || nextField == _activeKeyboardField) {
      return;
    }
    setState(() {
      _activeKeyboardField = nextField;
    });
  }

  /// Back walks the onboarding steps in reverse. Before the first step it
  /// returns to the profile picker, or leaves the app on first run.
  void _handleBack(BuildContext context, OnboardingState state) {
    final viewModel = context.read<OnboardingViewModel>();
    if (state.status != OnboardingStatus.idle) return;
    if (!_hasSelectedInputMethod) {
      final appFlow = context.read<AppFlowViewModel>();
      if (appFlow.state.profiles.isNotEmpty) {
        appFlow.showProfilePicker();
      } else {
        SystemNavigator.pop();
      }
      return;
    }
    switch (state.step) {
      case OnboardingStep.server:
        _handleBackToInputSelector();
      case OnboardingStep.authMethod:
        viewModel.returnToServerStep();
      case OnboardingStep.credentials:
        viewModel.returnToAuthMethodStep();
      case OnboardingStep.pin:
        viewModel.returnToCredentialsStep();
    }
  }

  void _handleBackToInputSelector() {
    final targetFocusNode = _focusNodeForInputMethod(_inputMethod);
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _hasSelectedInputMethod = false;
      _activeKeyboardField = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) targetFocusNode.requestFocus();
    });
  }

  void _handleInitialInputMethodSelected(
    BuildContext context,
    OnboardingInputMethod method,
  ) {
    final onboardingState = context.read<OnboardingViewModel>().state;
    final targetFocusNode = switch (onboardingState.step) {
      OnboardingStep.server => _serverFieldFocusNode,
      OnboardingStep.authMethod => _passwordAuthMethodFocusNode,
      OnboardingStep.credentials => switch (onboardingState.authMethod) {
        ImmichAuthMethod.password => _emailFieldFocusNode,
        ImmichAuthMethod.apiKey => _apiKeyFieldFocusNode,
      },
      OnboardingStep.pin =>
        _isConfirmingPin ? _confirmPinFieldFocusNode : _pinFieldFocusNode,
    };
    final activeKeyboardField = switch (onboardingState.step) {
      OnboardingStep.server => OnboardingKeyboardField.server,
      OnboardingStep.authMethod => null,
      OnboardingStep.credentials => switch (onboardingState.authMethod) {
        ImmichAuthMethod.password => OnboardingKeyboardField.email,
        ImmichAuthMethod.apiKey => OnboardingKeyboardField.apiKey,
      },
      OnboardingStep.pin =>
        _isConfirmingPin
            ? OnboardingKeyboardField.confirmPin
            : OnboardingKeyboardField.pin,
    };
    setState(() {
      _inputMethod = method;
      _hasSelectedInputMethod = true;
      _activeKeyboardField = activeKeyboardField;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      targetFocusNode.requestFocus();
    });
  }

  OnboardingKeyboardField? get _focusedKeyboardField {
    if (_serverFieldFocusNode.hasFocus) {
      return OnboardingKeyboardField.server;
    }
    if (_apiKeyFieldFocusNode.hasFocus) {
      return OnboardingKeyboardField.apiKey;
    }
    if (_emailFieldFocusNode.hasFocus) {
      return OnboardingKeyboardField.email;
    }
    if (_passwordFieldFocusNode.hasFocus) {
      return OnboardingKeyboardField.password;
    }
    if (_confirmPinFieldFocusNode.hasFocus) {
      return OnboardingKeyboardField.confirmPin;
    }
    if (_pinFieldFocusNode.hasFocus) {
      return OnboardingKeyboardField.pin;
    }
    return null;
  }

  void _handleAuthMethodChanged(
    BuildContext context,
    ImmichAuthMethod authMethod,
  ) {
    context.read<OnboardingViewModel>().selectAuthMethod(authMethod);
    setState(() {
      _activeKeyboardField = null;
    });
  }

  void _focusPasswordField() {
    _emailFieldFocusNode.unfocus();
    setState(() {
      _activeKeyboardField = OnboardingKeyboardField.password;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _passwordFieldFocusNode.requestFocus();
      if (_inputMethod == OnboardingInputMethod.tvKeyboard) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _passwordKeyboardFocusNode.requestFocus();
          }
        });
      }
    });
  }

  OnboardingInputMethod _defaultInputMethodFor(BuildContext context) {
    if (kIsWeb) {
      return OnboardingInputMethod.nativeKeyboard;
    }

    final platform = defaultTargetPlatform;
    return switch (platform) {
      TargetPlatform.android =>
        AppScale.of(context).isTvLayout
            ? OnboardingInputMethod.tvKeyboard
            : OnboardingInputMethod.nativeKeyboard,
      TargetPlatform.iOS ||
      TargetPlatform.macOS ||
      TargetPlatform.windows ||
      TargetPlatform.linux => OnboardingInputMethod.nativeKeyboard,
      TargetPlatform.fuchsia => OnboardingInputMethod.tvKeyboard,
    };
  }

  FocusNode _focusNodeForInputMethod(OnboardingInputMethod method) {
    return switch (method) {
      OnboardingInputMethod.tvKeyboard => _tvInputMethodFocusNode,
      OnboardingInputMethod.nativeKeyboard => _nativeInputMethodFocusNode,
    };
  }
}
