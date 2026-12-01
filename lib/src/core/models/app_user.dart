/// The signed-in user. Shared across features (e.g. recipe ownership).
class AppUser {
  const AppUser({
    required this.id,
    required this.email,
    required this.firstName,
    required this.lastName,
    this.isGuest = false,
  });

  final String id;
  final String email;
  final String firstName;
  final String lastName;

  /// Signed in with "Continue as guest": no email, password or name. The
  /// session works like any other, but it's lost on log out.
  final bool isGuest;
}
