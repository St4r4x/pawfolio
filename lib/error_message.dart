import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' show ClientException;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth_error_message.dart';
import 'documents.dart';
import 'repositories/household_repository.dart';

/// Whether the server didn't answer, or only to say that it is down. Anything
/// else is an answer.
bool isUnreachable(Object error) => switch (error) {
  ClientException() || TimeoutException() || AuthRetryableFetchException() => true,
  // Without a proper answer, the code is the HTTP status. 540 is a paused project.
  PostgrestException(:final code?) => RegExp(r'^5\d\d$').hasMatch(code),
  _ => false,
};

/// What to tell the user when loading or saving fails. The technical cause
/// only goes to the debug log. Auth forms use authErrorMessage instead.
String errorMessage(Object error) {
  if (error is RejectedDocument) return error.message;
  if (error is RejectedInvitation) return error.message;
  if (error is AuthException && !isUnreachable(error)) return authErrorMessage(error);
  debugPrint('$error');
  return isUnreachable(error)
      ? 'Impossible de contacter le serveur. Vérifie ta connexion.'
      : 'Une erreur est survenue, réessaie.';
}
