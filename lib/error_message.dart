import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' show ClientException;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth_error_message.dart';
import 'backup/backup.dart';
import 'documents.dart';
import 'repositories/household_repository.dart';

/// Whether the server didn't answer, or only to say that it is down. Anything
/// else is an answer.
bool isUnreachable(Object error) => switch (error) {
  ClientException() || TimeoutException() || AuthRetryableFetchException() => true,
  // Without a proper answer, the code is the HTTP status. 540 is a paused project.
  PostgrestException(:final code?) => RegExp(r'^5\d\d$').hasMatch(code),
  // The same for files, where it is the kind of error when nobody answered.
  StorageException(:final statusCode?) => !RegExp(r'^[1-4]\d\d$').hasMatch(statusCode),
  // A Wi-Fi that wants someone to sign in first answers in the server's place. Known by its
  // name only: dart:io isn't there in a browser.
  _ => '$error'.startsWith('HandshakeException'),
};

/// [nothing] without an answer nor a copy: the app was just updated, and never had the time
/// to keep one. What goes with these records did, and is worth showing.
Future<T> unlessUnreachable<T>(Future<T> records, T nothing) async {
  try {
    return await records;
  } catch (error) {
    if (!isUnreachable(error)) rethrow;
    return nothing;
  }
}

/// Hears of the errors the app has no words for. Set as the app starts.
void Function(Object error)? onUnexpectedError;

/// What to tell the user when loading or saving fails. The technical cause goes to the
/// debug log and to [onUnexpectedError]. Auth forms use authErrorMessage instead.
String errorMessage(Object error) {
  if (error is RejectedDocument) return error.message;
  if (error is RejectedInvitation) return error.message;
  if (error is RejectedBackup) return error.message;
  if (error is AuthException && !isUnreachable(error)) return authErrorMessage(error);
  debugPrint('$error');
  if (isUnreachable(error)) return 'Impossible de contacter le serveur. Vérifie ta connexion.';
  onUnexpectedError?.call(error);
  return 'Une erreur est survenue, réessaie.';
}
