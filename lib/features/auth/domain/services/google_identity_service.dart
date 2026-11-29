class GoogleSocialCredential {
  const GoogleSocialCredential({required this.idToken, required this.email});

  final String idToken;
  final String email;
}

/// A normal user decision, not an authentication failure.
class GoogleSignInCancelled implements Exception {
  const GoogleSignInCancelled();
}

abstract interface class GoogleIdentityService {
  Future<GoogleSocialCredential> authenticate();

  Future<void> signOut();
}
