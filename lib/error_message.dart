import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' show ClientException;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'documents.dart';
import 'repositories/household_repository.dart';

/// What to tell the user when loading or saving fails. The technical cause
/// only goes to the debug log. Auth forms use authErrorMessage instead.
String errorMessage(Object error) {
  if (error is RejectedDocument) return error.message;
  if (error is RejectedInvitation) return error.message;
  debugPrint('$error');
  final unreachable =
      error is ClientException ||
      error is TimeoutException ||
      error is AuthRetryableFetchException;
  return unreachable
      ? 'Impossible de contacter le serveur. Vérifie ta connexion.'
      : 'Une erreur est survenue, réessaie.';
}
