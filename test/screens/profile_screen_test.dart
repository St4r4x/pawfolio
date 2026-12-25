import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/providers/account_provider.dart';
import 'package:pawfolio/providers/app_version_provider.dart';
import 'package:pawfolio/providers/first_name_provider.dart';
import 'package:pawfolio/providers/household_provider.dart';
import 'package:pawfolio/providers/theme_mode_provider.dart';
import 'package:pawfolio/screens/profile/profile_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fake_account.dart';
import '../fake_household.dart';

void main() {
  late FakeAccount account;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    account = FakeAccount();
  });

  Future<ProviderContainer> open(WidgetTester tester, {String? firstName = 'Camille'}) async {
    tester.view
      // Tall enough for the whole page.
      ..physicalSize = const Size(780, 2200)
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      overrides: [
        accountRepositoryProvider.overrideWithValue(account),
        firstNameProvider.overrideWith((ref) => Stream.value(firstName)),
        emailProvider.overrideWith((ref) => Stream.value('camille@example.com')),
        householdRepositoryProvider.overrideWithValue(FakeHousehold()),
        appVersionProvider.overrideWith((ref) async => '1.2.3'),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: ProfileScreen()),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('says who is signed in, and which version this is', (tester) async {
    await open(tester);

    expect(find.text('Camille'), findsOneWidget);
    expect(find.text('camille@example.com'), findsOneWidget);
    expect(find.text('Pawfolio 1.2.3'), findsOneWidget);
    // Hidden until there is a page to open.
    expect(find.text('Politique de confidentialité'), findsNothing);
  });

  testWidgets('selecting Sombre updates themeModeProvider', (tester) async {
    final container = await open(tester);

    await tester.tap(find.text('Sombre'));
    await tester.pumpAndSettle();

    expect(container.read(themeModeProvider), ThemeMode.dark);
  });

  testWidgets('the first name can be added later', (tester) async {
    await open(tester, firstName: null);

    await tester.tap(find.text('Ajoute ton prénom'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Camille');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();

    expect(account.calls, ['prénom Camille']);
    expect(find.text('Enregistrer'), findsNothing);
  });

  testWidgets('deletes the account once confirmed', (tester) async {
    await open(tester);

    await tester.tap(find.text('Supprimer mon compte'));
    await tester.pumpAndSettle();
    expect(find.text('Supprimer ton compte ?'), findsOneWidget);
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(account.calls, isEmpty);

    await tester.tap(find.text('Supprimer mon compte'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Supprimer mon compte'));
    await tester.pumpAndSettle();
    expect(account.calls, ['suppression']);
    expect(find.text('Ton compte a été supprimé.'), findsOneWidget);
  });

  testWidgets('says so when the account could not be deleted', (tester) async {
    account.error = Exception('boom');
    await open(tester);

    await tester.tap(find.text('Supprimer mon compte'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Supprimer mon compte'));
    await tester.pumpAndSettle();

    expect(find.textContaining("Ton compte n'a pas été supprimé."), findsOneWidget);
    expect(find.text('Supprimer mon compte'), findsOneWidget);
  });

  testWidgets('offers the widget where the phone has them', (tester) async {
    const channel = MethodChannel('pawfolio/reminders_widget');
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return true;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null),
    );
    await open(tester);

    await tester.tap(find.text("Rappels sur l'écran d'accueil"));

    expect(calls, ['canAdd', 'add']);
  });
}
