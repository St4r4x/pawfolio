import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/screens/auth/login_screen.dart';

void main() {
  testWidgets('shows the name and the slogan above the form', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: LoginScreen())));

    expect(find.text('Le carnet de santé de vos compagnons poilus.'), findsOneWidget);
    expect(find.text('Pawfolio'), findsOneWidget);
  });

  testWidgets('toggles password visibility', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: LoginScreen())));

    TextField passwordField() => tester.widget<TextField>(find.byType(TextField).at(1));

    expect(passwordField().obscureText, isTrue);

    await tester.tap(find.byTooltip('Afficher le mot de passe'));
    await tester.pump();

    expect(passwordField().obscureText, isFalse);
    expect(find.byTooltip('Masquer le mot de passe'), findsOneWidget);
  });

  testWidgets("the keyboard's button submits the form", (tester) async {
    await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: LoginScreen())));

    await tester.enterText(find.byType(TextField).at(0), 'test@example.com');
    await tester.enterText(find.byType(TextField).at(1), '123');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();

    expect(find.text('Le mot de passe doit contenir au moins 6 caractères.'), findsOneWidget);
  });

  testWidgets('leaving an empty field says nothing yet', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: LoginScreen())));

    await tester.tap(find.byType(TextField).at(0));
    await tester.pump();
    await tester.tap(find.byType(TextField).at(1));
    await tester.pump();

    expect(find.text('Entre une adresse email valide.'), findsNothing);
  });

  testWidgets('shows inline error and blocks submit on invalid email', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: LoginScreen())));

    await tester.enterText(find.byType(TextField).at(0), 'not-an-email');
    await tester.tap(find.byType(TextField).at(1));
    await tester.pump();
    await tester.tap(find.text('Se connecter'));
    await tester.pump();

    expect(find.text('Entre une adresse email valide.'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });
}
