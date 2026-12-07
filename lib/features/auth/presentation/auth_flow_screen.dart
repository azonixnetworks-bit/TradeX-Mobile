import 'dart:async';

import 'package:flutter/material.dart';

import '../domain/entities/password_recovery_session.dart';
import '../domain/entities/registration_session.dart';
import '../domain/repositories/auth_repositories.dart';
import '../domain/repositories/pending_registration_repository.dart';
import '../domain/services/quick_unlock_service.dart';
import '../domain/services/google_identity_service.dart';
import 'auth_success_screen.dart';
import 'forgot_password_screen.dart';
import 'staged_login_screen.dart';
import 'new_password_screen.dart';
import 'register_screen.dart';
import 'signup_method_screen.dart';
import 'mobile_signup_screen.dart';
import 'registration_language_screen.dart';
import 'registration_agreements_screen.dart';
import 'registration_totp_setup_screen.dart';
import 'registration_details_screen.dart';
import 'registration_recovery_codes_screen.dart';
import 'registration_verification_gate_screen.dart';
import 'registration_pending_dashboard_screen.dart';
import 'splash_screen.dart';
import 'welcome_screen.dart';
import 'widgets/otp_verification_screen.dart';

import 'package:tradex_mobile/core/theme/tradex_design_system.dart';

enum _AuthStep {
  splash,
  welcome,
  login,
  loginMobileOtp,
  signupMethod,
  registerMobile,
  registerMobileOtp,
  registerMobileAgreements,
  register,
  registerEmailSimpleOtp,
  registerEmailAgreements,
  registerLanguage,
  registerDetails,
  registerGate,
  pendingRegistrationDashboard,
  registerEmailOtp,
  registerWhatsAppOtp,
  registerTotpSetup,
  registerTotpVerify,
  registerRecoveryCodes,
  registerComplete,
  forgotPassword,
  recoveryEmailOtp,
  recoveryWhatsAppOtp,
  recoveryTotp,
  newPassword,
  passwordResetComplete,
}

class AuthFlowScreen extends StatefulWidget {
  const AuthFlowScreen({
    super.key,
    required this.authRepository,
    required this.registrationRepository,
    required this.passwordRecoveryRepository,
    required this.onAuthenticated,
    this.quickUnlockConfig,
    this.onQuickUnlock,
    required this.quickUnlockService,
    required this.pendingRegistrationRepository,
    this.googleIdentityService,
  });

  final AuthRepositoryContract authRepository;
  final RegistrationRepositoryContract registrationRepository;
  final PasswordRecoveryRepositoryContract passwordRecoveryRepository;
  final QuickUnlockService quickUnlockService;
  final PendingRegistrationRepository pendingRegistrationRepository;
  final GoogleIdentityService? googleIdentityService;
  final VoidCallback onAuthenticated;
  final QuickUnlockConfig? quickUnlockConfig;
  final Future<void> Function()? onQuickUnlock;

  @override
  State<AuthFlowScreen> createState() => _AuthFlowScreenState();
}

class _AuthFlowScreenState extends State<AuthFlowScreen> {
  late _AuthStep _step;
  bool? _hasCompletedFirstLogin;
  SavedMobileLogin? _savedMobileLogin;

  RegistrationSession? _registrationSession;
  RegistrationTotpSetup? _registrationTotpSetup;
  RegistrationRecoveryCodes? _registrationRecoveryCodes;
  _RegistrationDraft? _registrationDraft;
  Future<void>? _pendingLoadFuture;
  late final Future<void> _loginHistoryFuture;
  GoogleSocialCredential? _googleSignupCredential;
  MobileSignupSelection? _mobileSignupSelection;
  PhoneAuthChallenge? _phoneAuthChallenge;
  PhoneLoginChallenge? _phoneLoginChallenge;
  String? _replacementDeviceUuid;
  String? _mobileSignupPassword;
  String? _mobileSignupPasswordConfirmation;
  EmailAuthChallenge? _emailAuthChallenge;
  bool _googleSignupBusy = false;
  String? _signupMethodError;

  RegistrationReferralValidatorContract get _referralValidator {
    final repository = widget.registrationRepository;
    if (repository is RegistrationReferralValidatorContract) {
      return repository as RegistrationReferralValidatorContract;
    }
    throw StateError('Referral validation service is unavailable.');
  }

  PasswordRecoverySession? _recoverySession;

  String _registrationEmail = '';
  String _registrationWhatsApp = '';
  String _registrationLanguageCode = 'en';
  String _recoveryEmail = '';
  String _recoveryWhatsApp = '';
  String _recoveryResetToken = '';
  bool _recoveryWhatsAppFirst = false;

  @override
  void initState() {
    super.initState();
    // Show the same branded splash on cold start, including quick unlock.
    _step = _AuthStep.splash;
    _loginHistoryFuture = _loadLoginHistory();
    _pendingLoadFuture = _restorePendingRegistration();
  }

  Future<void> _restorePendingRegistration() async {
    try {
      final pending = await widget.pendingRegistrationRepository.read();
      if (!mounted || pending == null) return;
      _registrationSession = pending.session;
      _registrationEmail = pending.email;
      _registrationWhatsApp = pending.phone;
    } catch (_) {
      // Secure-storage availability must not block normal login.
    }
  }

  Future<void> _loadLoginHistory() async {
    final completed = await widget.authRepository
        .hasCompletedFirstLogin()
        .catchError((Object _) => false);
    final savedMobile = await widget.authRepository
        .readSavedMobileLogin()
        .catchError((Object _) => null);
    if (mounted) {
      setState(() {
        _hasCompletedFirstLogin = completed;
        _savedMobileLogin = savedMobile;
      });
    }
  }

  void _setStep(_AuthStep step) {
    if (!mounted) {
      return;
    }

    setState(() {
      _step = step;
    });
  }

  void _showWelcome() => _setStep(_AuthStep.welcome);

  Future<void> _continueAfterSplash() async {
    await Future.wait([_pendingLoadFuture!, _loginHistoryFuture]);
    if (!mounted) return;
    if (_registrationSession != null) {
      _setStep(_AuthStep.pendingRegistrationDashboard);
      return;
    }
    if (_hasCompletedFirstLogin == true ||
        _savedMobileLogin != null ||
        widget.quickUnlockConfig != null) {
      _setStep(_AuthStep.login);
      return;
    }
    _setStep(_AuthStep.welcome);
  }

  void _showLogin() {
    _clearRegistration();
    _clearRecovery();
    _setStep(_AuthStep.login);
  }

  void _showSignupMethods() {
    _clearRegistration();
    _setStep(_AuthStep.signupMethod);
  }

  void _showEmailRegister() {
    _clearRegistration();
    _setStep(_AuthStep.register);
  }

  Future<void> _continueMobileSignup(MobileSignupSelection selection) async {
    final repository = widget.authRepository;
    if (repository is! PhoneAuthContract) {
      throw StateError('Mobile number login is unavailable in this build.');
    }
    final phoneRepository = repository as PhoneAuthContract;
    final challenge = await phoneRepository.startPhoneAuth(
      phone: selection.phone,
      countryCode: selection.countryCode,
    );
    if (!mounted) return;
    setState(() {
      _mobileSignupSelection = selection;
      _mobileSignupPassword = selection.password.isEmpty
          ? null
          : selection.password;
      _mobileSignupPasswordConfirmation = selection.passwordConfirmation.isEmpty
          ? null
          : selection.passwordConfirmation;
      _phoneAuthChallenge = challenge;
      _step = _AuthStep.registerMobileOtp;
    });
  }

  Future<void> _verifyPhoneAuth(String code) async {
    final repository = widget.authRepository;
    final challenge = _phoneAuthChallenge;
    if (repository is! PhoneAuthContract || challenge == null) {
      throw StateError('Mobile verification session is missing.');
    }
    await (repository as PhoneAuthContract).verifyPhoneAuth(challenge, code);
    _setStep(_AuthStep.registerMobileAgreements);
  }

  Future<void> _completePhoneAuth() async {
    final repository = widget.authRepository;
    final challenge = _phoneAuthChallenge;
    if (repository is! PhoneAuthContract || challenge == null) {
      throw StateError('Mobile verification session is missing.');
    }
    await (repository as PhoneAuthContract).completePhoneAuth(
      challenge,
      googleCredential: _googleSignupCredential?.idToken,
      password: _mobileSignupPassword,
      passwordConfirmation: _mobileSignupPasswordConfirmation,
    );
    // Keep onboarding completed independently from the retained login session.
    // A cold start must return registered users to Welcome back even when they
    // did not enable Quick Unlock or their short-lived session was cleared.
    await widget.authRepository.markFirstLoginCompleted();
    final mobile = _mobileSignupSelection;
    if (mobile != null) {
      final saved = SavedMobileLogin(
        phone: mobile.phone,
        countryCode: mobile.countryCode,
        countryName: mobile.countryName,
        dialCode: mobile.dialCode,
      );
      await widget.authRepository.saveMobileLogin(saved);
      _savedMobileLogin = saved;
    }
    widget.onAuthenticated();
  }

  Future<RegistrationLegalPolicy> _readRegistrationPolicy(String type) {
    final repository = widget.registrationRepository;
    if (repository is RegistrationLegalPolicyReaderContract) {
      return (repository as RegistrationLegalPolicyReaderContract)
          .readLegalPolicy(type);
    }
    return Future.error(StateError('Legal policy reader is unavailable.'));
  }

  Future<void> _startGoogleSignup() async {
    final service = widget.googleIdentityService;
    if (service == null) {
      setState(
        () => _signupMethodError =
            'Google sign-up is temporarily unavailable. Please use email.',
      );
      return;
    }
    setState(() {
      _googleSignupBusy = true;
      _signupMethodError = null;
    });
    try {
      final credential = await service.authenticate();
      if (!mounted) return;
      setState(() {
        _googleSignupCredential = credential;
        _step = _AuthStep.registerMobile;
      });
    } on GoogleSignInCancelled {
      // Closing the native account picker is a normal user action.
    } catch (_) {
      if (mounted) {
        setState(
          () => _signupMethodError =
              'Google sign-up could not be started. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _googleSignupBusy = false);
    }
  }

  void _showForgotPassword() {
    _clearRecovery();
    _setStep(_AuthStep.forgotPassword);
  }

  void _skipOnboarding() {
    _showLogin();
  }

  void _goBack() {
    switch (_step) {
      case _AuthStep.signupMethod:
        _showWelcome();
      case _AuthStep.registerMobile:
        _setStep(_AuthStep.signupMethod);
      case _AuthStep.registerMobileOtp:
        _setStep(_AuthStep.registerMobile);
      case _AuthStep.registerMobileAgreements:
        _setStep(_AuthStep.registerMobileOtp);
      case _AuthStep.register:
        _setStep(_AuthStep.signupMethod);
      case _AuthStep.registerEmailSimpleOtp:
        _setStep(_AuthStep.register);
      case _AuthStep.registerEmailAgreements:
        _setStep(_AuthStep.registerEmailSimpleOtp);
      case _AuthStep.registerLanguage:
        _setStep(
          _googleSignupCredential != null
              ? _AuthStep.signupMethod
              : _AuthStep.register,
        );
      case _AuthStep.registerDetails:
        _setStep(
          _googleSignupCredential != null
              ? _AuthStep.signupMethod
              : _AuthStep.register,
        );
      case _AuthStep.registerGate:
        _setStep(_AuthStep.pendingRegistrationDashboard);
      case _AuthStep.pendingRegistrationDashboard:
        _setStep(_AuthStep.login);
      case _AuthStep.registerEmailOtp:
        _setStep(_AuthStep.pendingRegistrationDashboard);
      case _AuthStep.registerWhatsAppOtp:
        _setStep(_AuthStep.registerEmailOtp);
      case _AuthStep.registerTotpSetup:
        _setStep(_AuthStep.registerWhatsAppOtp);
      case _AuthStep.registerTotpVerify:
        _setStep(_AuthStep.registerTotpSetup);
      case _AuthStep.registerRecoveryCodes:
        break;
      case _AuthStep.login:
        _showWelcome();
      case _AuthStep.loginMobileOtp:
        _setStep(_AuthStep.login);
      case _AuthStep.forgotPassword:
        _showLogin();
      case _AuthStep.recoveryEmailOtp:
        _setStep(
          _recoveryWhatsAppFirst
              ? _AuthStep.recoveryWhatsAppOtp
              : _AuthStep.forgotPassword,
        );
      case _AuthStep.recoveryWhatsAppOtp:
        _setStep(
          _recoveryWhatsAppFirst
              ? _AuthStep.forgotPassword
              : _AuthStep.recoveryEmailOtp,
        );
      case _AuthStep.recoveryTotp:
        _setStep(
          _recoveryWhatsAppFirst
              ? _AuthStep.recoveryEmailOtp
              : _AuthStep.recoveryWhatsAppOtp,
        );
      case _AuthStep.newPassword:
        _setStep(_AuthStep.recoveryTotp);
      case _AuthStep.registerComplete:
      case _AuthStep.passwordResetComplete:
      case _AuthStep.splash:
      case _AuthStep.welcome:
        break;
    }
  }

  void _clearRegistration() {
    unawaited(
      widget.pendingRegistrationRepository.clear().catchError((Object _) {}),
    );
    _registrationSession = null;
    _registrationTotpSetup = null;
    _registrationRecoveryCodes = null;
    _registrationDraft = null;
    _registrationEmail = '';
    _registrationWhatsApp = '';
    _registrationLanguageCode = 'en';
    _googleSignupCredential = null;
    _mobileSignupSelection = null;
    _phoneAuthChallenge = null;
    _mobileSignupPassword = null;
    _mobileSignupPasswordConfirmation = null;
    _emailAuthChallenge = null;
    _googleSignupBusy = false;
    _signupMethodError = null;
  }

  void _clearRecovery() {
    _recoverySession = null;
    _recoveryEmail = '';
    _recoveryWhatsApp = '';
    _recoveryResetToken = '';
    _recoveryWhatsAppFirst = false;
  }

  Future<void> _login({
    required String email,
    required String password,
    String? totpCode,
    String? recoveryCode,
    String? quickUnlockMethod,
    String? quickUnlockPin,
  }) async {
    await widget.authRepository.login(
      email: email,
      password: password,
      totpCode: totpCode,
      recoveryCode: recoveryCode,
      quickUnlockMethod: quickUnlockMethod,
      quickUnlockPin: quickUnlockPin,
    );

    await widget.authRepository.markFirstLoginCompleted();
  }

  Future<void> _googleLogin({
    required String idToken,
    required String totpCode,
  }) async {
    await widget.authRepository.loginWithGoogle(
      idToken: idToken,
      totpCode: totpCode,
    );
    await widget.authRepository.markFirstLoginCompleted();
  }

  Future<void> _configureQuickUnlock({
    required bool biometricEnabled,
    required bool passcodeEnabled,
    required String totpCode,
    String? pin,
  }) => widget.authRepository.configureQuickUnlockMethods(
    biometricEnabled: biometricEnabled,
    passcodeEnabled: passcodeEnabled,
    totpCode: totpCode,
    pin: pin,
  );

  Future<void> _collectRegistrationDetails({
    required String name,
    required String email,
    required String password,
    required String passwordConfirmation,
  }) async {
    final repository = widget.authRepository;
    if (repository is! SimplifiedEmailAuthContract) {
      throw StateError('Email registration is unavailable in this build.');
    }
    final challenge = await (repository as SimplifiedEmailAuthContract)
        .startEmailAuth(
          name: name,
          email: email,
          password: password,
          passwordConfirmation: passwordConfirmation,
        );
    if (!mounted) return;
    setState(() {
      _emailAuthChallenge = challenge;
      _step = _AuthStep.registerEmailSimpleOtp;
    });
  }

  Future<void> _verifySimpleEmail(String code) async {
    final repository = widget.authRepository;
    final challenge = _emailAuthChallenge;
    if (repository is! SimplifiedEmailAuthContract || challenge == null) {
      throw StateError('Email verification session is missing.');
    }
    await (repository as SimplifiedEmailAuthContract).verifyEmailAuth(
      challenge,
      code,
    );
    _setStep(_AuthStep.registerEmailAgreements);
  }

  Future<void> _completeSimpleEmail() async {
    final repository = widget.authRepository;
    final challenge = _emailAuthChallenge;
    if (repository is! SimplifiedEmailAuthContract || challenge == null) {
      throw StateError('Email verification session is missing.');
    }
    await (repository as SimplifiedEmailAuthContract).completeEmailAuth(
      challenge,
    );
    await widget.authRepository.markFirstLoginCompleted();
    widget.onAuthenticated();
  }

  Future<void> _completeRegistrationDetails({
    required String countryCode,
    required String phone,
    required String referralCode,
  }) async {
    final draft = _registrationDraft;
    if (draft == null) {
      throw StateError('Registration details are missing. Please start again.');
    }

    if (referralCode.trim().isNotEmpty &&
        !await _referralValidator.validateReferralCode(referralCode)) {
      throw StateError('The referral code is invalid or unavailable.');
    }

    // Registration is still pending; no authenticated access token is issued.
    final googleCredential = _googleSignupCredential;
    final RegistrationSession session;
    if (googleCredential != null) {
      final repository = widget.authRepository;
      if (repository is! GoogleOnboardingContract) {
        throw StateError('Google sign-up is unavailable in this build.');
      }
      final googleRepository = repository as GoogleOnboardingContract;
      session = await googleRepository.startGoogleOnboarding(
        credential: googleCredential.idToken,
        email: googleCredential.email,
        whatsappNumber: phone,
        countryCode: countryCode,
        languageCode: _registrationLanguageCode,
        referralCode: referralCode,
      );
    } else {
      session = await widget.registrationRepository.start(
        name: draft.name,
        email: draft.email,
        whatsappNumber: phone,
        password: draft.password,
        passwordConfirmation: draft.passwordConfirmation,
        countryCode: countryCode,
        languageCode: _registrationLanguageCode,
        referralCode: referralCode,
      );
    }

    try {
      await widget.pendingRegistrationRepository.save(
        session: session,
        name: draft.name,
        email: googleCredential?.email ?? draft.email,
        phone: phone,
      );
    } catch (_) {
      // In-memory verification remains available when keychain is unavailable.
    }

    if (!mounted) return;
    setState(() {
      _registrationSession = session;
      _registrationEmail = (googleCredential?.email ?? draft.email).trim();
      _registrationWhatsApp = phone.trim();
      _registrationDraft = null; // Stop retaining password data in the widget.
      _step = _AuthStep.pendingRegistrationDashboard;
    });
  }

  Future<void> _selectRegistrationLanguage(String languageCode) async {
    const supported = {'en', 'ta', 'si', 'hi', 'ml', 'te', 'ur'};
    final normalized = languageCode.trim().toLowerCase();
    if (!supported.contains(normalized)) {
      throw StateError('Select a supported learning language.');
    }
    if (!mounted) return;
    setState(() {
      _registrationLanguageCode = normalized;
      _step = _AuthStep.registerDetails;
    });
  }

  Future<void> _beginVerification() async {
    final session = _registrationSession;
    if (session == null || !session.expiresAt.isAfter(DateTime.now())) {
      _clearRegistration();
      _setStep(_AuthStep.signupMethod);
      return;
    }

    _setStep(_AuthStep.registerEmailOtp);
  }

  Future<void> _verifyRegistrationEmail(String code) async {
    final session = _registrationSession;

    if (session == null) {
      throw StateError('Registration session is missing.');
    }

    await widget.registrationRepository.verifyEmail(session, code);

    _setStep(_AuthStep.registerWhatsAppOtp);
  }

  Future<void> _resendRegistrationEmail() async {
    final session = _registrationSession;

    if (session == null) {
      throw StateError('Registration session is missing.');
    }

    await widget.registrationRepository.resendEmail(session);
  }

  Future<void> _verifyRegistrationWhatsApp(String code) async {
    final session = _registrationSession;

    if (session == null) {
      throw StateError('Registration session is missing.');
    }

    await widget.registrationRepository.verifyWhatsApp(session, code);

    final setup = await widget.registrationRepository.setupTotp(session);

    if (!mounted) {
      return;
    }

    setState(() {
      _registrationTotpSetup = setup;
      _step = _AuthStep.registerTotpSetup;
    });
  }

  Future<void> _resendRegistrationWhatsApp() async {
    final session = _registrationSession;

    if (session == null) {
      throw StateError('Registration session is missing.');
    }

    await widget.registrationRepository.resendWhatsApp(session);
  }

  Future<void> _confirmRegistrationTotp(String code) async {
    final session = _registrationSession;

    if (session == null) {
      throw StateError('Registration session is missing.');
    }

    final googleCredential = _googleSignupCredential;
    if (googleCredential != null) {
      final repository = widget.authRepository;
      if (repository is! GoogleOnboardingContract) {
        throw StateError('Google sign-up is unavailable in this build.');
      }
      final googleRepository = repository as GoogleOnboardingContract;
      await googleRepository.confirmGoogleOnboarding(
        session: session,
        credential: googleCredential.idToken,
        totpCode: code,
      );
      await widget.authRepository.markFirstLoginCompleted();
      try {
        await widget.pendingRegistrationRepository.clear();
      } catch (_) {}
      if (mounted) widget.onAuthenticated();
      return;
    }

    await widget.registrationRepository.confirmTotp(session, code);

    final recoveryCodes = await widget.registrationRepository
        .bootstrapRecoveryCodes(session);
    await widget.authRepository.markFirstLoginCompleted();
    try {
      await widget.pendingRegistrationRepository.clear();
    } catch (_) {
      // The completed session is no longer valid as pending state.
    }

    if (!mounted) {
      return;
    }

    setState(() {
      _registrationRecoveryCodes = recoveryCodes;
      _step = _AuthStep.registerRecoveryCodes;
    });
  }

  Future<void> _startRecovery({
    required String email,
    required String whatsappNumber,
  }) async {
    final session = await widget.passwordRecoveryRepository.start(
      email: email,
      whatsappNumber: whatsappNumber,
    );

    if (!mounted) return;

    if (!const {
      'VERIFY_EMAIL_OTP',
      'VERIFY_WHATSAPP_OTP',
    }.contains(session.nextAction)) {
      throw StateError('Invalid password recovery next step.');
    }

    setState(() {
      _recoverySession = session;
      _recoveryEmail = email.trim();
      _recoveryWhatsApp = whatsappNumber.trim();
      _recoveryWhatsAppFirst = session.nextAction == 'VERIFY_WHATSAPP_OTP';
      _step = _recoveryWhatsAppFirst
          ? _AuthStep.recoveryWhatsAppOtp
          : _AuthStep.recoveryEmailOtp;
    });
  }

  Future<void> _verifyRecoveryEmail(String code) async {
    final session = _recoverySession;

    if (session == null) {
      throw StateError('Password recovery session is missing.');
    }

    final result = await widget.passwordRecoveryRepository.verifyEmail(
      session,
      code,
    );
    if (result.nextAction == 'VERIFY_WHATSAPP_OTP') {
      _setStep(_AuthStep.recoveryWhatsAppOtp);
      return;
    }
    _recoveryResetToken = result.resetToken;
    _setStep(_AuthStep.newPassword);
  }

  Future<void> _resendRecoveryEmail() async {
    final session = _recoverySession;

    if (session == null) {
      throw StateError('Password recovery session is missing.');
    }

    await widget.passwordRecoveryRepository.resendEmail(session);
  }

  Future<void> _verifyRecoveryWhatsApp(String code) async {
    final session = _recoverySession;

    if (session == null) {
      throw StateError('Password recovery session is missing.');
    }

    final result = await widget.passwordRecoveryRepository.verifyWhatsApp(
      session,
      code,
    );
    if (result.nextAction == 'VERIFY_EMAIL_OTP') {
      _setStep(_AuthStep.recoveryEmailOtp);
      return;
    }
    _recoveryResetToken = result.resetToken;
    _setStep(_AuthStep.newPassword);
  }

  Future<void> _resendRecoveryWhatsApp() async {
    final session = _recoverySession;

    if (session == null) {
      throw StateError('Password recovery session is missing.');
    }

    await widget.passwordRecoveryRepository.resendWhatsApp(session);
  }

  Future<void> _verifyRecoveryTotp(String code) async {
    final session = _recoverySession;

    if (session == null) {
      throw StateError('Password recovery session is missing.');
    }

    await widget.passwordRecoveryRepository.verifyTotp(session, code);

    _setStep(_AuthStep.newPassword);
  }

  Future<void> _resendResetLink() async {
    final session = _recoverySession;

    if (session == null) {
      throw StateError('Password recovery session is missing.');
    }

    await widget.passwordRecoveryRepository.resendResetLink(session);
  }

  Future<void> _resetPassword({
    required String resetToken,
    required String password,
    required String passwordConfirmation,
  }) async {
    final session = _recoverySession;

    if (session == null) {
      throw StateError('Password recovery session is missing.');
    }

    await widget.passwordRecoveryRepository.resetPassword(
      session: session,
      resetToken: resetToken,
      password: password,
      passwordConfirmation: passwordConfirmation,
    );

    _setStep(_AuthStep.passwordResetComplete);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _goBack();
      },
      child: _buildStep(context),
    );
  }

  Widget _buildStep(BuildContext context) {
    switch (_step) {
      case _AuthStep.splash:
        return SplashScreen(onFinished: _continueAfterSplash);

      case _AuthStep.welcome:
        return WelcomeScreen(
          onGetStarted: _showSignupMethods,
          onSignIn: _showLogin,
          onSkip: _skipOnboarding,
        );

      case _AuthStep.login:
        return StagedLoginScreen(
          quickUnlockService: widget.quickUnlockService,
          initialMobileLogin: _savedMobileLogin,
          onBack: _showWelcome,
          onForgotPassword: _showForgotPassword,
          onCreateAccount: _showSignupMethods,
          onLogin: _login,
          onGoogleLogin: _googleLogin,
          onPhoneLogin: ({required phone, required password}) async {
            final repository = widget.authRepository;
            if (repository is! PhoneAuthContract) {
              throw StateError(
                'Mobile number login is unavailable in this build.',
              );
            }
            final result = await (repository as PhoneAuthContract)
                .loginWithPhone(phone: phone, password: password);
            if (result.requiresVerification) {
              setState(() {
                _phoneLoginChallenge = result.challenge;
                _replacementDeviceUuid = null;
                _step = _AuthStep.loginMobileOtp;
              });
              return false;
            }
            return true;
          },
          onAuthenticated: widget.onAuthenticated,
          onConfigureQuickUnlock: _configureQuickUnlock,
          googleIdentityService: widget.googleIdentityService,
          quickUnlockConfig: widget.quickUnlockConfig,
          onQuickUnlock: widget.onQuickUnlock,
        );

      case _AuthStep.loginMobileOtp:
        final usesTotp = _phoneLoginChallenge?.usesTotp ?? false;
        return MobileOtpVerificationScreen(
          subtitle: usesTotp
              ? 'Enter the current 6-digit code from your authenticator app.'
              : 'Enter the 6-digit SMS code to trust this device.',
          channelLabel: usesTotp
              ? 'Authenticator verification is required for this new device.'
              : 'Verification code sent to ${_phoneLoginChallenge?.phone ?? ''}.',
          beforeCodeField: _phoneLoginChallenge?.replacementRequired == true
              ? _DeviceReplacementSelector(
                  devices: _phoneLoginChallenge!.devices,
                  selectedUuid: _replacementDeviceUuid,
                  onChanged: (uuid) =>
                      setState(() => _replacementDeviceUuid = uuid),
                )
              : null,
          onVerify: (code) async {
            final repository = widget.authRepository;
            final challenge = _phoneLoginChallenge;
            if (repository is! PhoneAuthContract || challenge == null) {
              throw StateError('New-device verification session is missing.');
            }
            final replacementUuid = _replacementDeviceUuid;
            if (challenge.replacementRequired && replacementUuid == null) {
              throw StateError('Select the old mobile device to replace.');
            }
            await (repository as PhoneAuthContract).verifyPhoneLogin(
              challenge,
              code,
              replacementUuid ?? '',
            );
            widget.onAuthenticated();
          },
          onResend: usesTotp
              ? () async => throw StateError(
                  'Authenticator codes refresh automatically.',
                )
              : () async => throw StateError(
                  'Go back and sign in again to request another code.',
                ),
          onBack: () => _setStep(_AuthStep.login),
        );

      case _AuthStep.signupMethod:
        return SignupMethodScreen(
          onBack: _showWelcome,
          onGoogle: _startGoogleSignup,
          onEmail: _showEmailRegister,
          onMobile: () => _setStep(_AuthStep.registerMobile),
          onSignIn: _showLogin,
          googleBusy: _googleSignupBusy,
          errorMessage: _signupMethodError,
        );

      case _AuthStep.registerMobile:
        return MobileSignupScreen(
          onBack: () => _setStep(_AuthStep.signupMethod),
          onContinue: _continueMobileSignup,
          requirePassword: _googleSignupCredential == null,
        );

      case _AuthStep.registerMobileOtp:
        return MobileOtpVerificationScreen(
          subtitle: 'Enter the 6-digit verification code sent by SMS.',
          channelLabel:
              'Verification code sent to ${_phoneAuthChallenge?.phone ?? ''}.',
          onVerify: _verifyPhoneAuth,
          onResend: () async {
            final selection = _mobileSignupSelection;
            if (selection == null) {
              throw StateError('Mobile number is missing.');
            }
            await _continueMobileSignup(selection);
          },
          onBack: () => _setStep(_AuthStep.registerMobile),
        );

      case _AuthStep.registerMobileAgreements:
        return RegistrationAgreementsScreen(
          onBack: () => _setStep(_AuthStep.registerMobileOtp),
          onAccept: _completePhoneAuth,
          onReadLegalPolicy: _readRegistrationPolicy,
        );

      case _AuthStep.register:
        return RegisterScreen(
          onBack: () => _setStep(_AuthStep.signupMethod),
          onSignIn: _showLogin,
          onNext: _collectRegistrationDetails,
        );

      case _AuthStep.registerEmailSimpleOtp:
        return OtpVerificationScreen(
          title: 'Verify Your Email',
          subtitle: 'Enter the 6-digit verification code sent to your email.',
          codeLength: 6,
          titleIconAsset: 'assets/branding/email_verification.png',
          channelLabel:
              'Verification code sent to ${_emailAuthChallenge?.email ?? ''}.',
          onVerify: _verifySimpleEmail,
          onResend: () async => throw StateError(
            'Go back and submit the form again to request a new code.',
          ),
          onBack: () => _setStep(_AuthStep.register),
        );

      case _AuthStep.registerEmailAgreements:
        return RegistrationAgreementsScreen(
          onBack: () => _setStep(_AuthStep.registerEmailSimpleOtp),
          onAccept: _completeSimpleEmail,
          onReadLegalPolicy: _readRegistrationPolicy,
        );

      case _AuthStep.registerLanguage:
        return RegistrationLanguageScreen(
          onBack: () => _setStep(
            _googleSignupCredential != null
                ? _AuthStep.signupMethod
                : _AuthStep.register,
          ),
          onContinue: _selectRegistrationLanguage,
        );

      case _AuthStep.registerDetails:
        final mobile = _mobileSignupSelection;
        return RegistrationDetailsScreen(
          onBack: () => _setStep(
            _googleSignupCredential != null
                ? _AuthStep.signupMethod
                : _AuthStep.register,
          ),
          onContinue: _completeRegistrationDetails,
          onCheckReferralCode: _referralValidator.validateReferralCode,
          onReadLegalPolicy:
              widget.registrationRepository
                  is RegistrationLegalPolicyReaderContract
              ? (widget.registrationRepository
                        as RegistrationLegalPolicyReaderContract)
                    .readLegalPolicy
              : (_) => Future<RegistrationLegalPolicy>.error(
                  StateError('Legal policy reader is unavailable.'),
                ),
          initialCountryCode: mobile?.countryCode,
          initialCountryName: mobile?.countryName,
          initialDialCode: mobile?.dialCode,
          initialPhone: mobile?.phone,
        );
      case _AuthStep.pendingRegistrationDashboard:
        return RegistrationPendingDashboardScreen(
          email: _registrationEmail,
          onVerifyNow: _beginVerification,
          onExit: _showLogin,
        );
      case _AuthStep.registerGate:
        return RegistrationVerificationGateScreen(
          onVerify: _beginVerification,
          onBack: () => _setStep(_AuthStep.registerDetails),
        );

      case _AuthStep.registerEmailOtp:
        return OtpVerificationScreen(
          title: 'Verify Your Email',
          subtitle: 'Enter the 8 digits from the Trade X email code. The email may display it in TRX-XX XX XX XX format.',
          codeLength: 8,
          titleIconAsset: 'assets/branding/email_verification.png',
          channelLabel: 'Verification code sent to $_registrationEmail.',
          onVerify: _verifyRegistrationEmail,
          onResend: _resendRegistrationEmail,
          onBack: () => _setStep(_AuthStep.pendingRegistrationDashboard),
        );

      case _AuthStep.registerWhatsAppOtp:
        return MobileOtpVerificationScreen(
          subtitle: 'Enter the 6-digit verification code sent by SMS.',
          channelLabel: 'Verification code sent to $_registrationWhatsApp.',
          onVerify: _verifyRegistrationWhatsApp,
          onResend: _resendRegistrationWhatsApp,
          onBack: () => _setStep(_AuthStep.registerEmailOtp),
        );

      case _AuthStep.registerTotpSetup:
        final setup = _registrationTotpSetup;

        if (setup == null) {
          return const _MissingFlowState();
        }

        return RegistrationTotpSetupScreen(
          setup: setup,
          onBack: () => _setStep(_AuthStep.registerWhatsAppOtp),
          onContinue: () => _setStep(_AuthStep.registerTotpVerify),
        );

      case _AuthStep.registerTotpVerify:
        final totpDigits = _registrationTotpSetup?.digits ?? 6;
        return OtpVerificationScreen(
          title: 'Verify Authenticator',
          subtitle:
              'Enter the current $totpDigits-digit code from the authenticator app you just configured.',
          codeLength: totpDigits,
          singleInputBox: true,
          channelLabel:
              'This final security check activates your TradeX account.',
          onVerify: _confirmRegistrationTotp,
          onResend: () async {},
          onBack: () => _setStep(_AuthStep.registerTotpSetup),
          initialCooldownSeconds: 0,
          showResend: false,
        );

      case _AuthStep.registerRecoveryCodes:
        final recoveryCodes = _registrationRecoveryCodes;

        if (recoveryCodes == null) {
          return const _MissingFlowState();
        }

        return RegistrationRecoveryCodesScreen(
          recoveryCodes: recoveryCodes,
          onContinue: () => _setStep(_AuthStep.registerComplete),
        );

      case _AuthStep.registerComplete:
        return AuthSuccessScreen(
          title: 'Account Created',
          message: 'Email, mobile number, and authenticator verification are complete.',
          buttonLabel: 'Continue to Sign In',
          onContinue: _showLogin,
        );

      case _AuthStep.forgotPassword:
        return ForgotPasswordScreen(
          onBack: _showLogin,
          onSubmit: _startRecovery,
        );

      case _AuthStep.recoveryEmailOtp:
        return OtpVerificationScreen(
          title: 'Verify Recovery Email',
          subtitle:
              'Enter the 8 digits from the TradeX password recovery email.',
          codeLength: 8,
          channelLabel: _recoveryEmail.isEmpty
              ? 'If eligible, a code was sent to your registered email.'
              : 'If eligible, a code was sent to $_recoveryEmail.',
          onVerify: _verifyRecoveryEmail,
          onResend: _resendRecoveryEmail,
          onBack: () => _setStep(
            _recoveryWhatsAppFirst
                ? _AuthStep.recoveryWhatsAppOtp
                : _AuthStep.forgotPassword,
          ),
        );

      case _AuthStep.recoveryWhatsAppOtp:
        return OtpVerificationScreen(
          title: 'Verify Recovery Mobile Number',
          subtitle: 'Enter the 6-digit recovery code sent by SMS.',
          codeLength: 6,
          channelLabel: _recoveryWhatsApp.isEmpty
              ? 'Recovery code sent to your registered mobile number.'
              : 'Recovery verification for $_recoveryWhatsApp.',
          onVerify: _verifyRecoveryWhatsApp,
          onResend: _resendRecoveryWhatsApp,
          onBack: () => _setStep(
            _recoveryWhatsAppFirst
                ? _AuthStep.forgotPassword
                : _AuthStep.recoveryEmailOtp,
          ),
        );

      case _AuthStep.recoveryTotp:
        return OtpVerificationScreen(
          title: 'Verify Authenticator',
          subtitle: 'Enter the current 6-digit authenticator code for your TradeX account.',
          codeLength: 6,
          singleInputBox: true,
          channelLabel: 'After verification, TradeX will email a short-lived password reset link.',
          onVerify: _verifyRecoveryTotp,
          onResend: () async {},
          onBack: () => _setStep(
            _recoveryWhatsAppFirst
                ? _AuthStep.recoveryEmailOtp
                : _AuthStep.recoveryWhatsAppOtp,
          ),
          initialCooldownSeconds: 0,
          showResend: false,
        );

      case _AuthStep.newPassword:
        final session = _recoverySession;

        if (session == null) {
          return const _MissingFlowState();
        }

        return NewPasswordScreen(
          recoveryId: session.id,
          issuedResetToken: _recoveryResetToken,
          onBack: () => _setStep(
            _recoveryWhatsAppFirst
                ? _AuthStep.recoveryWhatsAppOtp
                : _AuthStep.recoveryEmailOtp,
          ),
          onResendLink: _resendResetLink,
          onSubmit: _resetPassword,
        );

      case _AuthStep.passwordResetComplete:
        return AuthSuccessScreen(
          title: 'Password Updated',
          message: 'Your password has been reset and previous sessions have been invalidated.',
          buttonLabel: 'Sign In Again',
          onContinue: _showLogin,
        );
    }
  }
}

class _DeviceReplacementSelector extends StatelessWidget {
  const _DeviceReplacementSelector({
    required this.devices,
    required this.selectedUuid,
    required this.onChanged,
  });

  final List<ReplaceableDevice> devices;
  final String? selectedUuid;
  final ValueChanged<String> onChanged;

  String _date(DateTime? value) {
    if (value == null) return 'Unknown';
    final local = value.toLocal();
    return '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')} '
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text(
        'Choose the old device to replace',
        style: TextStyle(
          fontSize: 15 * TradeXTypography.scale,
          fontWeight: TradeXTypography.extraBold,
        ),
      ),
      const SizedBox(height: 8),
      for (final device in devices)
        Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            key: ValueKey('replace-device-${device.uuid}'),
            onTap: () => onChanged(device.uuid),
            leading: Icon(
              selectedUuid == device.uuid
                  ? Icons.radio_button_checked
                  : Icons.radio_button_off,
            ),
            title: Text(
              device.deviceName ?? device.deviceModel ?? 'Mobile device',
              style: const TextStyle(fontWeight: TradeXTypography.bold),
            ),
            subtitle: Text(
              '${device.deviceModel ?? 'Unknown model'} • App ${device.appVersion ?? 'Unknown'}\n'
              'Registered ${_date(device.registeredAt)} • Last seen ${_date(device.lastSeenAt)}',
            ),
            isThreeLine: true,
          ),
        ),
    ],
  );
}

class _MissingFlowState extends StatelessWidget {
  const _MissingFlowState();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Text(
          'This security flow has expired. Please start again.',
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

class _RegistrationDraft {
  const _RegistrationDraft({
    required this.name,
    required this.email,
    required this.whatsappNumber,
    required this.password,
    required this.passwordConfirmation,
    required this.countryCode,
    required this.referralCode,
  });

  final String name;
  final String email;
  final String whatsappNumber;
  final String password;
  final String passwordConfirmation;
  final String countryCode;
  final String referralCode;
}
