import 'package:google_sign_in/google_sign_in.dart';

import '../domain/services/google_identity_service.dart';

class GoogleSignInService implements GoogleIdentityService {
  GoogleSignInService({GoogleSignIn? signIn})
    : _signIn = signIn ?? GoogleSignIn.instance;

  static const serverClientId = String.fromEnvironment(
    'TRADEX_GOOGLE_SERVER_CLIENT_ID',
    defaultValue:
        '197722584965-6gbpu9dhnl21jgnjsi9373r550bovfcf.apps.googleusercontent.com',
  );

  final GoogleSignIn _signIn;
  Future<void>? _initialization;

  @override
  Future<GoogleSocialCredential> authenticate() async {
    if (serverClientId.isEmpty) {
      throw StateError(
        'Google sign-in is not configured in this build. Contact TradeX support.',
      );
    }

    await (_initialization ??= _signIn.initialize(
      serverClientId: serverClientId,
    ));

    if (!_signIn.supportsAuthenticate()) {
      throw UnsupportedError('Google sign-in is unavailable on this device.');
    }

    final GoogleSignInAccount account;
    try {
      account = await _signIn.authenticate();
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled ||
          error.code == GoogleSignInExceptionCode.interrupted) {
        throw const GoogleSignInCancelled();
      }
      rethrow;
    }
    final idToken = account.authentication.idToken;
    if (idToken == null || idToken.isEmpty) {
      throw StateError('Google did not return a secure identity token.');
    }

    return GoogleSocialCredential(idToken: idToken, email: account.email);
  }

  @override
  Future<void> signOut() async {
    await (_initialization ??= _signIn.initialize(
      serverClientId: serverClientId.isEmpty ? null : serverClientId,
    ));
    await _signIn.signOut();
  }
}
