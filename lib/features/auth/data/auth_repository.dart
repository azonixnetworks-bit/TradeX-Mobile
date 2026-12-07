import 'package:uuid/uuid.dart';

import '../../../core/auth/auth_session.dart';
import '../../../core/auth/device_credential_service.dart';
import '../../../core/auth/secure_session_store.dart';
import '../../../core/device/device_identity.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/tradex_api_client.dart';
import '../domain/repositories/auth_repositories.dart';
import '../domain/entities/registration_session.dart';

class AuthRepository
    implements
        AuthRepositoryContract,
        GoogleOnboardingContract,
        PhoneAuthContract,
        SimplifiedEmailAuthContract {
  AuthRepository(
    this._apiClient,
    this._sessionStore,
    this._deviceIdentity, {
    DeviceCredentialService credentialService = const DeviceCredentialService(),
  }) : // Named publicly so tests can inject a platform-channel fake.
       // ignore: prefer_initializing_formals
       _credentialService = credentialService;

  final TradeXApiClient _apiClient;
  final SecureSessionStore _sessionStore;
  SecureSessionStore get sessionStore => _sessionStore;
  final DeviceIdentity _deviceIdentity;
  final DeviceCredentialService _credentialService;
  final Uuid _uuid = const Uuid();

  @override
  Future<PhoneAuthChallenge> startPhoneAuth({
    required String phone,
    required String countryCode,
  }) async {
    final response = await _apiClient.publicPost('/api/v1/auth/phone/start', {
      'phone': phone,
      'country_code': countryCode,
    });
    final data = Map<String, dynamic>.from(response['data'] as Map);
    return PhoneAuthChallenge(
      id: data['challenge_id'] as String,
      token: data['challenge_token'] as String,
      phone: data['phone'] as String,
    );
  }

  @override
  Future<void> verifyPhoneAuth(
    PhoneAuthChallenge challenge,
    String otpCode,
  ) async {
    await _apiClient.publicPost('/api/v1/auth/phone/verify', {
      'challenge_id': challenge.id,
      'challenge_token': challenge.token,
      'otp_code': otpCode.trim(),
    });
  }

  @override
  Future<AuthSession> completePhoneAuth(
    PhoneAuthChallenge challenge, {
    String? googleCredential,
    String? password,
    String? passwordConfirmation,
  }) async {
    final device = await _deviceIdentity.load();
    final response = await _apiClient.publicPost(
      '/api/v1/auth/phone/complete',
      {
        'challenge_id': challenge.id,
        'challenge_token': challenge.token,
        'accept_risk': true,
        'accept_disclaimer': true,
        'accept_terms': true,
        'google_credential': googleCredential,
        'password': ?password,
        'password_confirmation': ?passwordConfirmation,
        ...device.toApiJson(),
      },
    );
    final data = Map<String, dynamic>.from(response['data'] as Map);
    final session = _sessionFrom(data);
    await _sessionStore.writeSession(session);
    await markFirstLoginCompleted();
    return session;
  }

  @override
  Future<PhoneLoginResult> loginWithPhone({
    required String phone,
    required String password,
  }) async {
    final device = await _deviceIdentity.load();
    final response = await _apiClient.publicPost('/api/v1/auth/phone/login', {
      'phone': phone.trim(),
      'password': password,
      ...device.toApiJson(),
    });
    final data = Map<String, dynamic>.from(response['data'] as Map);
    if (data['verification_required'] == true) {
      return PhoneLoginResult.verification(
        PhoneLoginChallenge(
          id: data['challenge_id'] as String,
          token: data['challenge_token'] as String,
          phone: data['phone'] as String,
          verificationMethod: (data['verification_method'] as String? ?? 'SMS')
              .toUpperCase(),
          replacementRequired:
              data['device_replacement_required'] as bool? ?? false,
          devices: ((data['devices'] as List?) ?? const [])
              .whereType<Map>()
              .map((raw) {
                final item = Map<String, dynamic>.from(raw);
                return ReplaceableDevice(
                  uuid: item['uuid'] as String,
                  deviceName: item['device_name'] as String?,
                  deviceModel: item['device_model'] as String?,
                  appVersion: item['app_version'] as String?,
                  registeredAt: DateTime.tryParse(
                    item['registered_at'] as String? ?? '',
                  ),
                  lastSeenAt: DateTime.tryParse(
                    item['last_seen_at'] as String? ?? '',
                  ),
                );
              })
              .toList(growable: false),
        ),
      );
    }
    final session = _sessionFrom(data);
    await _sessionStore.writeSession(session);
    await markFirstLoginCompleted();
    return PhoneLoginResult.session(session);
  }

  @override
  Future<AuthSession> verifyPhoneLogin(
    PhoneLoginChallenge challenge,
    String otpCode,
    String replaceDeviceUuid,
  ) async {
    final device = await _deviceIdentity.load();
    final response = await _apiClient.publicPost(
      '/api/v1/auth/phone/login/verify',
      {
        'challenge_id': challenge.id,
        'challenge_token': challenge.token,
        'otp_code': otpCode.trim(),
        'replace_device_uuid': replaceDeviceUuid,
        ...device.toApiJson(),
      },
    );
    final data = Map<String, dynamic>.from(response['data'] as Map);
    final session = _sessionFrom(data);
    await _sessionStore.writeSession(session);
    await markFirstLoginCompleted();
    return session;
  }

  @override
  Future<EmailAuthChallenge> startEmailAuth({
    required String name,
    required String email,
    required String password,
    required String passwordConfirmation,
  }) async {
    final response = await _apiClient.publicPost('/api/v1/auth/email/start', {
      'name': name,
      'email': email,
      'password': password,
      'password_confirmation': passwordConfirmation,
    });
    final data = Map<String, dynamic>.from(response['data'] as Map);
    return EmailAuthChallenge(
      id: data['challenge_id'] as String,
      token: data['challenge_token'] as String,
      email: data['email'] as String,
    );
  }

  @override
  Future<void> verifyEmailAuth(
    EmailAuthChallenge challenge,
    String otpCode,
  ) async {
    await _apiClient.publicPost('/api/v1/auth/email/verify', {
      'challenge_id': challenge.id,
      'challenge_token': challenge.token,
      'otp_code': otpCode.trim(),
    });
  }

  @override
  Future<AuthSession> completeEmailAuth(EmailAuthChallenge challenge) async {
    final device = await _deviceIdentity.load();
    final response = await _apiClient.publicPost(
      '/api/v1/auth/email/complete',
      {
        'challenge_id': challenge.id,
        'challenge_token': challenge.token,
        'accept_risk': true,
        'accept_disclaimer': true,
        'accept_terms': true,
        ...device.toApiJson(),
      },
    );
    final data = Map<String, dynamic>.from(response['data'] as Map);
    final session = _sessionFrom(data);
    await _sessionStore.writeSession(session);
    await markFirstLoginCompleted();
    return session;
  }

  /// Restores a session only after local Quick Unlock has succeeded.
  ///
  /// A session created without "Remember this device" deliberately has no
  /// Quick Unlock configuration. It is cleared at the next app launch rather
  /// than becoming a silent persistent login.
  @override
  Future<AuthSession?> restoreRememberedSession() async {
    if (await _sessionStore.readQuickUnlock() == null) {
      await _sessionStore.clearSession();
      return null;
    }

    return _restoreStoredSession();
  }

  @override
  Future<AuthSession?> restoreSessionAfterQuickUnlock() async {
    final config = await _sessionStore.readQuickUnlock();
    if (config == null) return null;
    return quickLogin(config);
  }

  Future<AuthSession?> _restoreStoredSession() async {
    final session = await _sessionStore.readSession();

    if (session == null) {
      return null;
    }

    if (session.refreshTokenExpired) {
      await _sessionStore.clearSession();
      return null;
    }

    if (session.accessTokenExpired) {
      try {
        return await _apiClient.refreshSession();
      } on ApiException catch (error) {
        if (error.shouldClearSession) {
          await _sessionStore.clearSession();
          return null;
        }

        rethrow;
      }
    }

    return session;
  }

  @override
  Future<AuthSession> login({
    required String email,
    required String password,
    String? totpCode,
    String? recoveryCode,
    String? quickUnlockMethod,
    String? quickUnlockPin,
  }) async {
    final device = await _deviceIdentity.load();
    final previousQuickUnlock = await _sessionStore.readQuickUnlock();
    DeviceCredential? credential;

    if (quickUnlockMethod != null) {
      credential = await _credentialService.create(
        credentialId: _uuid.v4(),
        requireBiometric: quickUnlockMethod == 'BIOMETRIC',
      );
    }

    final payload = <String, dynamic>{
      'email': email.trim().toLowerCase(),

      'password': password,

      ...device.toApiJson(),

      if (totpCode != null && totpCode.trim().isNotEmpty)
        'totp_code': totpCode.trim(),

      if (recoveryCode != null && recoveryCode.trim().isNotEmpty)
        'recovery_code': recoveryCode.trim(),

      if (quickUnlockMethod?.isNotEmpty == true)
        'quick_unlock_method': quickUnlockMethod!,

      if (credential != null) ...<String, dynamic>{
        'quick_unlock_credential_id': credential.id,
        'quick_unlock_credential_algorithm': credential.algorithm,
        'quick_unlock_credential_public_key': credential.publicKey,
      },
    };

    Map<String, dynamic> response;
    try {
      response = await _apiClient.publicPost('/api/v1/auth/login', payload);
    } catch (_) {
      if (credential != null) await _credentialService.delete(credential.id);
      rethrow;
    }

    final rawData = response['data'];

    if (rawData is! Map) {
      throw const ApiException(
        message: 'TradeX returned an invalid login response.',
      );
    }

    final data = Map<String, dynamic>.from(rawData);
    final session = _sessionFrom(data);

    await _sessionStore.writeSession(session);

    if (credential != null &&
        data['quick_unlock_method'] == quickUnlockMethod) {
      try {
        await _sessionStore.writeQuickUnlock(
          method: quickUnlockMethod!,
          email: email.trim().toLowerCase(),
          credentialId: credential.id,
          pin: quickUnlockPin,
        );
        if (previousQuickUnlock != null &&
            previousQuickUnlock.credentialId != credential.id) {
          await _credentialService.delete(previousQuickUnlock.credentialId);
        }
      } catch (_) {
        await _bestEffortForgetServerCredential();
        try {
          await _apiClient.postJson('/api/v1/auth/logout', const {});
        } catch (_) {
          // The local session is cleared below even if the network drops.
        }
        await _sessionStore.clearSession();
        await _credentialService.delete(credential.id);
        rethrow;
      }
    } else if (credential != null) {
      await _credentialService.delete(credential.id);
    } else if (previousQuickUnlock != null) {
      await _credentialService.delete(previousQuickUnlock.credentialId);
      await _sessionStore.clearQuickUnlock();
    }

    return session;
  }

  @override
  Future<AuthSession> loginWithGoogle({
    required String idToken,
    required String totpCode,
  }) async {
    final device = await _deviceIdentity.load();
    final response = await _apiClient.publicPost(
      '/api/v1/auth/social/google/login',
      <String, dynamic>{
        'credential': idToken,
        'totp_code': totpCode.trim(),
        ...device.toApiJson(),
      },
    );
    final rawData = response['data'];
    if (rawData is! Map) {
      throw const ApiException(
        message: 'TradeX returned an invalid Google login response.',
      );
    }
    final session = _sessionFrom(Map<String, dynamic>.from(rawData));
    await _sessionStore.writeSession(session);
    return session;
  }

  @override
  Future<RegistrationSession> startGoogleOnboarding({
    required String credential,
    required String email,
    required String whatsappNumber,
    required String countryCode,
    required String languageCode,
    required String referralCode,
  }) async {
    final response = await _apiClient.publicPost(
      '/api/v1/auth/social/google/onboard',
      <String, dynamic>{
        'credential': credential,
        'email': email.trim().toLowerCase(),
        'whatsapp_number': whatsappNumber.trim(),
        'country_code': countryCode.trim().toUpperCase(),
        'language_code': languageCode.trim().toLowerCase(),
        if (referralCode.trim().isNotEmpty)
          'referral_code': referralCode.trim().toUpperCase(),
      },
    );
    final data = response['data'];
    if (data is! Map) {
      throw const ApiException(
        message: 'TradeX returned an invalid Google registration response.',
      );
    }
    final json = Map<String, dynamic>.from(data);
    return RegistrationSession(
      id: json['registration_id'] as String,
      token: json['registration_token'] as String,
      expiresAt: DateTime.parse(json['expires_at'] as String),
    );
  }

  @override
  Future<AuthSession> confirmGoogleOnboarding({
    required RegistrationSession session,
    required String credential,
    required String totpCode,
  }) async {
    final device = await _deviceIdentity.load();
    final response = await _apiClient.publicPost(
      '/api/v1/auth/social/google/onboard/confirm',
      <String, dynamic>{
        'registration_id': session.id,
        'registration_token': session.token,
        'credential': credential,
        'totp_code': totpCode.trim(),
        ...device.toApiJson(),
      },
    );
    final rawData = response['data'];
    if (rawData is! Map) {
      throw const ApiException(
        message: 'TradeX returned an invalid Google registration response.',
      );
    }
    final authSession = _sessionFrom(Map<String, dynamic>.from(rawData));
    await _sessionStore.writeSession(authSession);
    return authSession;
  }

  @override
  Future<void> logout({bool forgetDevice = false}) async {
    final quickUnlock = await _sessionStore.readQuickUnlock();
    try {
      if (forgetDevice) {
        await _bestEffortForgetServerCredential();
      }
      await _apiClient.postJson(
        '/api/v1/auth/logout',
        const <String, dynamic>{},
      );
    } finally {
      await _apiClient.clearOfflineData();
      await _sessionStore.clearSession();
      if (forgetDevice && quickUnlock != null) {
        await _credentialService.delete(quickUnlock.credentialId);
        await _sessionStore.clearQuickUnlock();
      }
    }
  }

  @override
  Future<void> logoutAll() async {
    final quickUnlock = await _sessionStore.readQuickUnlock();
    try {
      await _apiClient.postJson('/api/v1/auth/logout-all', const {});
    } finally {
      await _apiClient.clearOfflineData();
      await _sessionStore.clearSession();
      if (quickUnlock != null) {
        await _credentialService.delete(quickUnlock.credentialId);
      }
      await _sessionStore.clearQuickUnlock();
    }
  }

  Future<void> clearLocalSession() async {
    await _apiClient.clearOfflineData();
    await _sessionStore.clearSession();
  }

  @override
  Future<QuickUnlockConfig?> quickUnlockConfiguration() {
    return _sessionStore.readQuickUnlock();
  }

  @override
  Future<Map<String, dynamic>> quickUnlockStatus() async {
    final response = await _apiClient.getJson('/api/v1/security/quick-unlock');
    final data = response['data'];
    if (data is! Map) return <String, dynamic>{};

    final status = Map<String, dynamic>.from(data);
    final local = await _sessionStore.readQuickUnlock();
    final serverCredentialId = status['credential_id']?.toString();

    if (status['enabled'] != true) {
      if (local != null) {
        await _credentialService.delete(local.credentialId);
        await _sessionStore.clearQuickUnlock();
      }
      status['local_biometric_enabled'] = false;
      status['local_passcode_enabled'] = false;
      return status;
    }

    final localReady =
        local != null &&
        local.credentialId == serverCredentialId &&
        await _credentialService.contains(local.credentialId);
    if (!localReady) {
      if (local != null) {
        await _credentialService.delete(local.credentialId);
        await _sessionStore.clearQuickUnlock();
      }
      status['enabled'] = false;
      status['enrolled'] = false;
      status['requires_reenrollment'] = true;
      status['local_state'] = 'CREDENTIAL_MISSING';
    }

    status['local_biometric_enabled'] = localReady && local.hasBiometric;
    status['local_passcode_enabled'] = localReady && local.hasPasscode;

    return status;
  }

  @override
  Future<QuickUnlockConfig?> readLocalQuickUnlockConfig() {
    return _sessionStore.readQuickUnlock();
  }

  @override
  Future<void> configureQuickUnlock({
    required bool enabled,
    String? method,
    required String totpCode,
    String? pin,
  }) async {
    await configureQuickUnlockMethods(
      biometricEnabled: enabled && method == 'BIOMETRIC',
      passcodeEnabled: enabled && method == 'PIN',
      totpCode: totpCode,
      pin: pin,
    );
  }

  @override
  Future<void> configureQuickUnlockMethods({
    required bool biometricEnabled,
    required bool passcodeEnabled,
    required String totpCode,
    String? pin,
  }) async {
    if (!biometricEnabled && !passcodeEnabled) {
      await _apiClient.patchJson('/api/v1/security/quick-unlock', {
        'enabled': false,
        if (totpCode.trim().isNotEmpty) 'totp_code': totpCode.trim(),
      });
      final previous = await _sessionStore.readQuickUnlock();
      if (previous != null) {
        await _credentialService.delete(previous.credentialId);
      }
      await _sessionStore.clearQuickUnlock();
      return;
    }

    final method = biometricEnabled && passcodeEnabled
        ? 'BOTH'
        : biometricEnabled
        ? 'BIOMETRIC'
        : 'PIN';
    final previous = await _sessionStore.readQuickUnlock();
    final credential = await _credentialService.create(
      credentialId: _uuid.v4(),
      // When passcode is available the app must be able to sign after its
      // own secure local PIN verification. Biometric-only credentials stay
      // hardware-bound to a successful biometric prompt.
      requireBiometric: biometricEnabled && !passcodeEnabled,
    );
    try {
      await _apiClient.patchJson('/api/v1/security/quick-unlock', {
        'enabled': true,
        'method': method,
        if (totpCode.trim().isNotEmpty) 'totp_code': totpCode.trim(),
        'credential_id': credential.id,
        'credential_algorithm': credential.algorithm,
        'credential_public_key': credential.publicKey,
      });
    } catch (_) {
      await _credentialService.delete(credential.id);
      rethrow;
    }

    try {
      await _sessionStore.writeQuickUnlockMethods(
        email:
            (await _sessionStore.readSession())?.user['email']?.toString() ??
            '',
        credentialId: credential.id,
        biometricEnabled: biometricEnabled,
        passcodeEnabled: passcodeEnabled,
        pin: pin,
        previous: previous,
      );
      if (previous != null && previous.credentialId != credential.id) {
        await _credentialService.delete(previous.credentialId);
      }
    } catch (_) {
      await _bestEffortForgetServerCredential();
      await _credentialService.delete(credential.id);
      rethrow;
    }
  }

  @override
  Future<AuthSession> quickLogin(QuickUnlockConfig config) async {
    final device = await _deviceIdentity.load();
    if (!await _credentialService.contains(config.credentialId)) {
      await clearLocalQuickUnlock();
      throw const ApiException(
        message: 'Quick login is no longer available on this device. Sign in with email, password and authenticator code to set it up again.',
        statusCode: 401,
        code: 'QUICK_UNLOCK_CREDENTIAL_MISSING',
      );
    }

    final challengeResponse = await _apiClient.publicPost(
      '/api/v1/auth/quick-unlock/challenge',
      <String, dynamic>{
        'credential_id': config.credentialId,
        'installation_id': device.installationId,
      },
    );
    final challenge = Map<String, dynamic>.from(
      challengeResponse['data'] as Map,
    );
    final challengeId = challenge['challenge_id'] as String;
    final nonce = challenge['nonce'] as String;
    final message = DeviceCredentialService.canonicalMessage(
      challengeId: challengeId,
      credentialId: config.credentialId,
      installationId: device.installationId,
      nonce: nonce,
    );
    final signature = await _credentialService.sign(
      credentialId: config.credentialId,
      message: message,
    );

    final verifyResponse = await _apiClient.publicPost(
      '/api/v1/auth/quick-unlock/verify',
      <String, dynamic>{
        'challenge_id': challengeId,
        'credential_id': config.credentialId,
        'installation_id': device.installationId,
        'nonce': nonce,
        'signature': signature,
      },
    );
    final data = Map<String, dynamic>.from(verifyResponse['data'] as Map);
    final session = _sessionFrom(data);
    await _sessionStore.writeSession(session);
    return session;
  }

  @override
  Future<void> clearLocalQuickUnlock() async {
    final config = await _sessionStore.readQuickUnlock();
    if (config != null) await _credentialService.delete(config.credentialId);
    await _sessionStore.clearQuickUnlock();
    await _sessionStore.clearSession();
  }

  AuthSession _sessionFrom(Map<String, dynamic> data) {
    final now = DateTime.now();
    return AuthSession(
      accessToken: data['access_token'] as String,
      refreshToken: data['refresh_token'] as String,
      accessExpiresAt: now.add(
        Duration(seconds: (data['expires_in'] as num).toInt()),
      ),
      refreshExpiresAt: now.add(
        Duration(seconds: (data['refresh_expires_in'] as num).toInt()),
      ),
      sessionUuid: data['session_uuid'] as String,
      user: Map<String, dynamic>.from(data['user'] as Map),
    );
  }

  Future<void> _bestEffortForgetServerCredential() async {
    try {
      await _apiClient.deleteJson('/api/v1/security/quick-unlock');
    } catch (_) {
      // Local key removal still prevents this installation from signing.
    }
  }

  @override
  Future<bool> hasCompletedFirstLogin() {
    return _sessionStore.hasCompletedFirstLogin();
  }

  @override
  Future<void> markFirstLoginCompleted() {
    return _sessionStore.markFirstLoginCompleted();
  }

  @override
  Future<SavedMobileLogin?> readSavedMobileLogin() {
    return _sessionStore.readSavedMobileLogin();
  }

  @override
  Future<void> saveMobileLogin(SavedMobileLogin value) {
    return _sessionStore.saveMobileLogin(value);
  }
}
