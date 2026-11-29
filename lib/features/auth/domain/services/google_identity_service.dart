class GoogleSocialCredential {
  const GoogleSocialCredential({required this.idToken, required this.email});

  final String idToken;
  final String email;
}

abstract interface class GoogleIdentityService {
  Future<GoogleSocialCredential> authenticate();

  Future<void> signOut();
}
