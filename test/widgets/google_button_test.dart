import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:pawfolio/google_accounts.dart';
import 'package:pawfolio/providers/google_accounts_provider.dart';
import 'package:pawfolio/screens/auth/login_screen.dart';
import 'package:pawfolio/screens/auth/signup_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthRetryableFetchException;

class _FakeAccounts implements GoogleAccounts {
  int signIns = 0;
  Completer<void> answer = Completer();

  @override
  String get clientId => 'web-client';

  @override
  Future<void> signIn() {
    signIns++;
    return answer.future;
  }
}

void main() {
  final button = find.text('Continuer avec Google');

  Future<_FakeAccounts> open(WidgetTester tester, {Widget page = const LoginScreen()}) async {
    final accounts = _FakeAccounts();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [googleAccountsProvider.overrideWithValue(accounts)],
        child: MaterialApp(home: page),
      ),
    );
    return accounts;
  }

  testWidgets('is not offered by an app that Google does not know', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: LoginScreen())));
    expect(button, findsNothing);
    expect(find.text('ou avec ton email'), findsNothing);
  });

  for (final page in const [LoginScreen(), SignupScreen()]) {
    testWidgets('comes above the form on $page', (tester) async {
      await open(tester, page: page);
      expect(
        tester.getBottomLeft(button).dy,
        lessThan(tester.getTopLeft(find.byType(TextField).first).dy),
      );
    });
  }

  testWidgets('shows that it is working, and signs in once', (tester) async {
    final accounts = await open(tester);
    await tester.tap(button);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(find.byType(OutlinedButton));
    expect(accounts.signIns, 1);

    // Signed in, or the user changed their mind: the button is there again.
    accounts.answer.complete();
    await tester.pumpAndSettle();
    expect(button, findsOneWidget);
    expect(find.textContaining("n'a pas pu"), findsNothing);
  });

  testWidgets('says what went wrong, and what to do instead', (tester) async {
    final accounts = await open(tester);
    await tester.tap(button);
    accounts.answer.completeError(
      const GoogleSignInException(
        code: GoogleSignInExceptionCode.unknownError,
        description: 'No credential available',
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text("Google n'a pas pu te connecter. Réessaie, ou utilise ton adresse email."),
      findsOneWidget,
    );

    // The message goes away when trying again.
    accounts.answer = Completer();
    await tester.tap(button);
    await tester.pump();
    expect(find.textContaining("n'a pas pu"), findsNothing);
    accounts.answer.completeError(AuthRetryableFetchException());
    await tester.pumpAndSettle();
    expect(
      find.text('Impossible de contacter le serveur. Vérifie ta connexion.'),
      findsOneWidget,
    );
  });
}
