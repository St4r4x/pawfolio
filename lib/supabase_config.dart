class SupabaseConfig {
  static const url = String.fromEnvironment('SUPABASE_URL');
  static const anonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  /// Where the password-reset email sends the user back on Android. Must match
  /// the intent filter in AndroidManifest.xml and be listed in the Supabase
  /// project's redirect URLs (additional_redirect_urls in supabase/config.toml
  /// for the local stack).
  static const passwordResetRedirect = 'com.pawfolio.pawfolio://reset-password';
}
