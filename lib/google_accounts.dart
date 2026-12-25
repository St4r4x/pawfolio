import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Signing in with Google.
abstract interface class GoogleAccounts {
  /// Lets the user pick an account, then opens a session with it. An address that
  /// already has a Pawfolio account keeps it. Does nothing when the user changes
  /// their mind.
  Future<void> signIn();
}

/// Signing in with Google from a browser: it leaves for Google's page, then comes back to
/// [returnTo], where Supabase opens the session as the app starts.
class BrowserGoogleAccounts implements GoogleAccounts {
  BrowserGoogleAccounts(this._auth, {required this.returnTo});

  final GoTrueClient _auth;

  /// Has to be among the redirect URLs of the Supabase project.
  final Uri returnTo;

  @override
  Future<void> signIn() => _auth.signInWithOAuth(
    OAuthProvider.google,
    redirectTo: '$returnTo',
    // Google would otherwise take the last account used in this browser.
    queryParams: const {'prompt': 'select_account'},
  );
}

/// Signing in with one of the phone's Google accounts. Google has already checked
/// the address, so there is no email to confirm.
class PhoneGoogleAccounts implements GoogleAccounts {
  PhoneGoogleAccounts(this._auth, {required this.clientId});

  final GoTrueClient _auth;

  /// Whom Google makes its answer out to: the "Web application" client, which is
  /// the one Supabase knows. Android's own client is only declared at Google.
  final String clientId;

  /// Google's side can only be set up once.
  Future<void>? _ready;

  @override
  Future<void> signIn() async {
    await (_ready ??= GoogleSignIn.instance.initialize(serverClientId: clientId));
    final GoogleSignInAccount account;
    try {
      account = await GoogleSignIn.instance.authenticate();
    } on GoogleSignInException catch (error) {
      debugPrint('$error');
      if (_changedTheirMind(error)) return;
      rethrow;
    }
    // Supabase only asks for an access token along with an ID token that mentions
    // one. Android's doesn't, and getting one could mean another question to the
    // user.
    await _auth.signInWithIdToken(
      provider: OAuthProvider.google,
      idToken: account.authentication.idToken!,
    );
  }

  /// Google also reports as canceled what it refuses once the account is picked,
  /// for instance an app signed with a key it doesn't know
  /// (https://github.com/flutter/flutter/issues/184918). Saying nothing then would
  /// look like a dead button.
  static bool _changedTheirMind(GoogleSignInException error) =>
      error.code == GoogleSignInExceptionCode.canceled &&
      !(error.description ?? '').contains('reauth failed');
}
