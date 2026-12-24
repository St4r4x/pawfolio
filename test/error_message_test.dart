import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart';
import 'package:pawfolio/error_message.dart';

void main() {
  test('network failures point to the connection', () {
    const expected = 'Impossible de contacter le serveur. Vérifie ta connexion.';
    expect(errorMessage(ClientException('Failed host lookup')), expected);
    expect(errorMessage(TimeoutException('too slow')), expected);
  });

  test('anything else stays generic and hides the technical cause', () {
    expect(errorMessage(Exception('PGRST301')), 'Une erreur est survenue, réessaie.');
  });
}
