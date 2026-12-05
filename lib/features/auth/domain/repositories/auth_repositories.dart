import '../../../../core/auth/auth_session.dart';
import '../entities/password_recovery_session.dart';
import '../entities/registration_session.dart';

abstract interface class AuthRepositoryContract {
  Future<AuthSession?> restoreRememberedSession();
  Future<AuthSession?> restoreSessionAfterQuickUnlock();
  Future<AuthSession> login({
    required String email,
    required String password,
    String? totpCode,
    String? recoveryCode,
    String? quickUnlockMethod,
    String? quickUnlockPin,
  });
  Future<AuthSession> loginWithGoogle({
    required String idToken,
    required String totpCode,
  });
  Future<void> logout({bool forgetDevice = false});
  Future<void> logoutAll();
  Future<QuickUnlockConfig?> quickUnlockConfiguration();
  Future<Map<String, dynamic>> quickUnlockStatus();
  Future<QuickUnlockConfig?> readLocalQuickUnlockConfig();
  Future<void> configureQuickUnlock({
    required bool enabled,
    String? method,
    required String totpCode,
    String? pin,
  });
  Future<void> configureQuickUnlockMethods({
    required bool biometricEnabled,
    required bool passcodeEnabled,
    required String totpCode,
    String? pin,
  });
  Future<AuthSession> quickLogin(QuickUnlockConfig config);
  Future<void> clearLocalQuickUnlock();
  Future<bool> hasCompletedFirstLogin();
  Future<void> markFirstLoginCompleted();
  Future<SavedMobileLogin?> readSavedMobileLogin();
  Future<void> saveMobileLogin(SavedMobileLogin value);
}

class SavedMobileLogin {
  const SavedMobileLogin({
    required this.phone,
    required this.countryCode,
    required this.countryName,
    required this.dialCode,
  });

  final String phone;
  final String countryCode;
  final String countryName;
  final String dialCode;
}

/// Optional social-registration capability, kept separate so existing auth
/// repository fakes and the password login contract remain stable.
abstract interface class GoogleOnboardingContract {
  Future<RegistrationSession> startGoogleOnboarding({
    required String credential,
    required String email,
    required String whatsappNumber,
    required String countryCode,
    required String languageCode,
    required String referralCode,
  });

  Future<AuthSession> confirmGoogleOnboarding({
    required RegistrationSession session,
    required String credential,
    required String totpCode,
  });
}

class PhoneAuthChallenge {
  const PhoneAuthChallenge({
    required this.id,
    required this.token,
    required this.phone,
  });
  final String id;
  final String token;
  final String phone;
}

class PhoneLoginChallenge {
  const PhoneLoginChallenge({
    required this.id,
    required this.token,
    required this.phone,
    required this.verificationMethod,
    this.replacementRequired = false,
    this.devices = const [],
  });
  final String id;
  final String token;
  final String phone;
  final String verificationMethod;
  final bool replacementRequired;
  final List<ReplaceableDevice> devices;

  bool get usesTotp => verificationMethod == 'TOTP';
}

class ReplaceableDevice {
  const ReplaceableDevice({
    required this.uuid,
    this.deviceName,
    this.deviceModel,
    this.appVersion,
    this.registeredAt,
    this.lastSeenAt,
  });

  final String uuid;
  final String? deviceName;
  final String? deviceModel;
  final String? appVersion;
  final DateTime? registeredAt;
  final DateTime? lastSeenAt;
}

class PhoneLoginResult {
  const PhoneLoginResult.session(this.session) : challenge = null;
  const PhoneLoginResult.verification(this.challenge) : session = null;
  final AuthSession? session;
  final PhoneLoginChallenge? challenge;
  bool get requiresVerification => challenge != null;
}

abstract interface class PhoneAuthContract {
  Future<PhoneAuthChallenge> startPhoneAuth({
    required String phone,
    required String countryCode,
  });
  Future<void> verifyPhoneAuth(PhoneAuthChallenge challenge, String otpCode);
  Future<AuthSession> completePhoneAuth(
    PhoneAuthChallenge challenge, {
    String? googleCredential,
    String? password,
    String? passwordConfirmation,
  });
  Future<PhoneLoginResult> loginWithPhone({
    required String phone,
    required String password,
  });
  Future<AuthSession> verifyPhoneLogin(
    PhoneLoginChallenge challenge,
    String otpCode,
    String replaceDeviceUuid,
  );
}

class EmailAuthChallenge {
  const EmailAuthChallenge({
    required this.id,
    required this.token,
    required this.email,
  });
  final String id;
  final String token;
  final String email;
}

abstract interface class SimplifiedEmailAuthContract {
  Future<EmailAuthChallenge> startEmailAuth({
    required String name,
    required String email,
    required String password,
    required String passwordConfirmation,
  });
  Future<void> verifyEmailAuth(EmailAuthChallenge challenge, String otpCode);
  Future<AuthSession> completeEmailAuth(EmailAuthChallenge challenge);
}

class QuickUnlockConfig {
  const QuickUnlockConfig({
    required this.method,
    required this.email,
    required this.credentialId,
    this.biometricEnabled = false,
    this.pinSalt,
    this.pinHash,
    this.failedAttempts = 0,
    this.lockedUntil,
  });

  final String method;
  final String email;
  final String credentialId;
  final bool biometricEnabled;
  final String? pinSalt;
  final String? pinHash;
  final int failedAttempts;
  final DateTime? lockedUntil;

  bool get hasBiometric =>
      biometricEnabled || method == 'BIOMETRIC' || method == 'BOTH';
  bool get hasPasscode => pinSalt != null && pinHash != null;

  QuickUnlockConfig copyWith({
    int? failedAttempts,
    DateTime? lockedUntil,
    bool clearLock = false,
  }) => QuickUnlockConfig(
    method: method,
    email: email,
    credentialId: credentialId,
    biometricEnabled: biometricEnabled,
    pinSalt: pinSalt,
    pinHash: pinHash,
    failedAttempts: failedAttempts ?? this.failedAttempts,
    lockedUntil: clearLock ? null : lockedUntil ?? this.lockedUntil,
  );
}

abstract interface class RegistrationRepositoryContract {
  Future<RegistrationSession> start({
    required String name,
    required String email,
    required String whatsappNumber,
    required String password,
    required String passwordConfirmation,
    required String countryCode,
    required String languageCode,
    required String referralCode,
  });
  Future<void> verifyEmail(RegistrationSession session, String otpCode);
  Future<void> resendEmail(RegistrationSession session);
  Future<void> verifyWhatsApp(RegistrationSession session, String otpCode);
  Future<void> resendWhatsApp(RegistrationSession session);
  Future<RegistrationTotpSetup> setupTotp(RegistrationSession session);
  Future<void> confirmTotp(RegistrationSession session, String totpCode);
  Future<RegistrationRecoveryCodes> bootstrapRecoveryCodes(
    RegistrationSession session,
  );
}

/// Optional capability so existing registration repository fakes remain compatible.
abstract interface class RegistrationReferralValidatorContract {
  Future<bool> validateReferralCode(String referralCode);
}

/// Public legal documents shown before an account session exists.
abstract interface class RegistrationLegalPolicyReaderContract {
  Future<RegistrationLegalPolicy> readLegalPolicy(String policyType);
}

class RegistrationLegalPolicy {
  const RegistrationLegalPolicy({
    required this.title,
    required this.content,
    required this.versionNumber,
  });

  final String title;
  final String content;
  final int versionNumber;
}

abstract interface class PasswordRecoveryRepositoryContract {
  Future<PasswordRecoverySession> start({
    required String email,
    required String whatsappNumber,
  });
  Future<PasswordRecoveryVerificationResult> verifyEmail(
    PasswordRecoverySession session,
    String otpCode,
  );
  Future<void> resendEmail(PasswordRecoverySession session);
  Future<PasswordRecoveryVerificationResult> verifyWhatsApp(
    PasswordRecoverySession session,
    String otpCode,
  );
  Future<void> resendWhatsApp(PasswordRecoverySession session);
  Future<void> verifyTotp(PasswordRecoverySession session, String totpCode);
  Future<void> resendResetLink(PasswordRecoverySession session);
  Future<void> resetPassword({
    required PasswordRecoverySession session,
    required String resetToken,
    required String password,
    required String passwordConfirmation,
  });
}

class PasswordRecoveryVerificationResult {
  const PasswordRecoveryVerificationResult({
    required this.nextAction,
    this.resetToken = '',
  });

  final String nextAction;
  final String resetToken;
}
