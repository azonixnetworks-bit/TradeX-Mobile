import '../../../core/network/api_exception.dart';
import '../../../core/network/tradex_api_client.dart';
import '../domain/entities/registration_session.dart';
import '../models/registration_session.dart' as dto;
import '../domain/repositories/auth_repositories.dart';

class RegistrationRepository
    implements
        RegistrationRepositoryContract,
        RegistrationReferralValidatorContract,
        RegistrationLegalPolicyReaderContract {
  RegistrationRepository(this._apiClient);

  final TradeXApiClient _apiClient;

  @override
  Future<RegistrationLegalPolicy> readLegalPolicy(String policyType) async {
    final normalized = policyType.trim().toUpperCase();
    try {
      final response = await _apiClient.publicGet(
        '/api/v1/legal/policies/$normalized',
      );
      final data = _data(response);
      final title = data['title'];
      final content = data['content'];
      final version = data['version_number'];
      if (title is! String || content is! String || version is! num) {
        throw const ApiException(
          message: 'TradeX returned an invalid legal policy response.',
        );
      }
      return RegistrationLegalPolicy(
        title: title,
        content: content,
        versionNumber: version.toInt(),
      );
    } on ApiException {
      // The public website already exposes these baseline policies. Keep
      // registration usable until an admin publishes the versioned API copy.
      return switch (normalized) {
        'TRADING_RISK_DISCLOSURE' => const RegistrationLegalPolicy(
          title: 'Trading Risk Disclosure',
          versionNumber: 1,
          content: 'Market risk\n\nFinancial markets can move rapidly. A loss may occur and may be substantial depending on the instrument, strategy and risk controls used.\n\nIndependent decisions\n\nYou remain responsible for your own decisions. TradeX OS does not place trades or make decisions on your behalf.\n\nSeek appropriate advice\n\nConsider independent professional advice where appropriate for your circumstances before risking capital.',
        ),
        'TERMS_OF_SERVICE' => const RegistrationLegalPolicy(
          title: 'Terms of Use',
          versionNumber: 1,
          content: 'Educational purpose\n\nTradeX OS, operated by Billionaire Trading Institute (PV00296953), provides educational content, market information and workflow tools. Nothing on this platform is personal investment, legal or tax advice.\n\nResponsible use\n\nYou must use the platform lawfully, keep account access secure and not attempt to disrupt, misuse or reverse engineer the service.\n\nNo outcome guarantee\n\nMarkets involve risk. Past activity, educational examples or tools do not guarantee a result or future performance.',
        ),
        _ => throw const ApiException(
          message: 'The requested legal policy is unavailable.',
        ),
      };
    }
  }

  @override
  Future<bool> validateReferralCode(String referralCode) async {
    final response = await _apiClient.publicPost(
      '/api/v1/auth/register/referral/validate',
      <String, dynamic>{
        if (referralCode.trim().isNotEmpty)
          'referral_code': referralCode.trim().toUpperCase(),
      },
    );

    final data = _data(response);
    if (data['valid'] is! bool) {
      throw const ApiException(
        message: 'TradeX returned an invalid referral validation response.',
      );
    }
    return data['valid'] as bool;
  }

  @override
  Future<RegistrationSession> start({
    required String name,
    required String email,
    required String whatsappNumber,
    required String password,
    required String passwordConfirmation,
    required String countryCode,
    required String languageCode,
    required String referralCode,
  }) async {
    final response = await _apiClient.publicPost(
      '/api/v1/auth/register/start',
      <String, dynamic>{
        'name': name.trim(),
        'email': email.trim().toLowerCase(),
        'whatsapp_number': whatsappNumber.trim(),
        'password': password,
        'password_confirmation': passwordConfirmation,
        'country_code': countryCode.trim().toUpperCase(),
        'language_code': languageCode.trim().toLowerCase(),
        'referral_code': referralCode.trim().toUpperCase(),
      },
    );

    return dto.RegistrationSession.fromJson(_data(response));
  }

  @override
  Future<void> verifyEmail(RegistrationSession session, String otpCode) async {
    await _apiClient.publicPost(
      '/api/v1/auth/register/email/verify',
      <String, dynamic>{
        ..._sessionPayload(session),
        'otp_code': otpCode.trim(),
      },
    );
  }

  @override
  Future<void> resendEmail(RegistrationSession session) async {
    await _apiClient.publicPost(
      '/api/v1/auth/register/email/resend',
      _sessionPayload(session),
    );
  }

  @override
  Future<void> verifyWhatsApp(
    RegistrationSession session,
    String otpCode,
  ) async {
    await _apiClient.publicPost(
      '/api/v1/auth/register/whatsapp/verify',
      <String, dynamic>{
        ..._sessionPayload(session),
        'otp_code': otpCode.trim(),
      },
    );
  }

  @override
  Future<void> resendWhatsApp(RegistrationSession session) async {
    await _apiClient.publicPost(
      '/api/v1/auth/register/whatsapp/resend',
      _sessionPayload(session),
    );
  }

  @override
  Future<RegistrationTotpSetup> setupTotp(RegistrationSession session) async {
    final response = await _apiClient.publicPost(
      '/api/v1/auth/register/totp/setup',
      _sessionPayload(session),
    );

    return dto.RegistrationTotpSetup.fromJson(_data(response));
  }

  @override
  Future<void> confirmTotp(RegistrationSession session, String totpCode) async {
    final response = await _apiClient.publicPost(
      '/api/v1/auth/register/totp/confirm',
      <String, dynamic>{
        ..._sessionPayload(session),
        'totp_code': totpCode.trim(),
      },
    );

    final data = _data(response);

    if (data['completed'] != true) {
      throw const ApiException(
        message: 'TradeX registration could not be completed.',
      );
    }
  }

  @override
  Future<RegistrationRecoveryCodes> bootstrapRecoveryCodes(
    RegistrationSession session,
  ) async {
    final response = await _apiClient.publicPost(
      '/api/v1/auth/register/recovery-codes',
      _sessionPayload(session),
    );

    return dto.RegistrationRecoveryCodes.fromJson(_data(response));
  }

  Map<String, dynamic> _sessionPayload(RegistrationSession session) {
    return <String, dynamic>{
      'registration_id': session.id,
      'registration_token': session.token,
    };
  }

  Map<String, dynamic> _data(Map<String, dynamic> response) {
    final raw = response['data'];

    if (raw is! Map) {
      throw const ApiException(
        message: 'TradeX returned an invalid registration response.',
      );
    }

    return Map<String, dynamic>.from(raw);
  }
}
