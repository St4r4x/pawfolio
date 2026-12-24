class SupabaseConfig {
  static const url = String.fromEnvironment('SUPABASE_URL');
  static const anonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  // Where the links in emails send the user back on Android. Each must match an
  // intent filter in AndroidManifest.xml and be listed in the Supabase project's
  // redirect URLs (additional_redirect_urls in supabase/config.toml for the
  // local stack).
  static const passwordResetRedirect = 'com.pawfolio.pawfolio://reset-password';
  static const emailConfirmationRedirect = 'com.pawfolio.pawfolio://confirm-email';
}
