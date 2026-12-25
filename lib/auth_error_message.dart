import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth_errors.dart';

String authErrorMessage(Object error) {
  if (error is AuthRetryableFetchException) {
    return 'Impossible de contacter le serveur. Vérifie ta connexion.';
  }
  if (error is AuthException) {
    return mapAuthError(error.message);
  }
  // No Google account on the phone, no Google services, or an app Google doesn't
  // know: nothing tells them apart for sure, and the way out is the same.
  if (error is GoogleSignInException) {
    return "Google n'a pas pu te connecter. Réessaie, ou utilise ton adresse email.";
  }
  return 'Impossible de contacter le serveur. Vérifie ta connexion.';
}
