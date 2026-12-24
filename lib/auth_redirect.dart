String? authRedirect({
  required bool loggedIn,
  required String location,
  bool isPasswordRecovery = false,
  bool needsOnboarding = false,
}) {
  // Gated on loggedIn: the sticky recovery flag can outlive the session
  // (e.g. a failed background token refresh signs the user out), and
  // without this gate a signed-out recovery session would ping-pong
  // between here and the logged-out redirect below forever.
  if (isPasswordRecovery && loggedIn) {
    return location == '/reset-password' ? null : '/reset-password';
  }
  final publicAuthRoute =
      location == '/login' ||
      location == '/signup' ||
      location == '/forgot-password';
  if (!loggedIn && !publicAuthRoute) return '/login';
  // Most accounts are confirmed from an email, which leads anywhere but to the
  // welcome pages.
  if (loggedIn && needsOnboarding) return location == '/onboarding' ? null : '/onboarding';
  if (loggedIn && publicAuthRoute) return '/';
  return null;
}
