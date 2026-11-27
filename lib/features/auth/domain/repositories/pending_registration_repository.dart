import '../entities/registration_session.dart';

/// A pending registration session is not an authenticated user session.
/// Credentials and passwords are never persisted in this snapshot.
class PendingRegistrationSnapshot {
  const PendingRegistrationSnapshot({
    required this.session,
    required this.name,
    required this.email,
    required this.phone,
  });

  final RegistrationSession session;
  final String name;
  final String email;
  final String phone;
}

abstract interface class PendingRegistrationRepository {
  Future<void> save({
    required RegistrationSession session,
    required String name,
    required String email,
    required String phone,
  });

  Future<PendingRegistrationSnapshot?> read();

  Future<void> clear();
}
