import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../app_config.dart';
import '../browser.dart';
import '../google_accounts.dart';

/// Null where the app can't sign in with Google: only Android and browsers are declared
/// there.
final googleAccountsProvider = Provider<GoogleAccounts?>((ref) {
  if (AppConfig.googleClientId.isEmpty) return null;
  final auth = Supabase.instance.client.auth;
  if (ref.watch(browserProvider) case final browser?) {
    return BrowserGoogleAccounts(auth, returnTo: browser.address);
  }
  if (defaultTargetPlatform != TargetPlatform.android) return null;
  return PhoneGoogleAccounts(auth, clientId: AppConfig.googleClientId);
});
