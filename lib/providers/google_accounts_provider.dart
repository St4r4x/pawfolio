import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../app_config.dart';
import '../google_accounts.dart';

/// Null where the app can't sign in with Google: only Android is declared there.
final googleAccountsProvider = Provider<GoogleAccounts?>(
  (ref) => AppConfig.googleClientId.isEmpty ||
          kIsWeb ||
          defaultTargetPlatform != TargetPlatform.android
      ? null
      : GoogleAccounts(Supabase.instance.client.auth, clientId: AppConfig.googleClientId),
);
