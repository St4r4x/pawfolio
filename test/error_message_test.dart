import 'dart:async';
import 'dart:io' show HandshakeException;

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart';
import 'package:pawfolio/error_message.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('network failures point to the connection', () {
    const expected = 'Impossible de contacter le serveur. Vérifie ta connexion.';
    expect(errorMessage(ClientException('Failed host lookup')), expected);
    expect(errorMessage(TimeoutException('too slow')), expected);
    expect(errorMessage(AuthRetryableFetchException()), expected);
    // The server's own proxy answers, not the database.
    expect(errorMessage(const PostgrestException(message: '', code: '503')), expected);
    // A Wi-Fi with a page of its own to go through first.
    expect(errorMessage(const HandshakeException('certificate')), expected);
  });

  test('anything else stays generic and hides the technical cause', () {
    expect(errorMessage(Exception('PGRST301')), 'Une erreur est survenue, réessaie.');
    expect(
      errorMessage(const PostgrestException(message: 'denied', code: '42501')),
      'Une erreur est survenue, réessaie.',
    );
  });
}
