import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' show ClientException;
import 'package:pawfolio/providers/current_user_id_provider.dart';
import 'package:pawfolio/providers/favorite_vets_provider.dart';
import 'package:pawfolio/providers/household_provider.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/providers/text_sharer_provider.dart';
import 'package:pawfolio/repositories/household_repository.dart';
import 'package:pawfolio/screens/profile/widgets/household_section.dart';

import '../fake_household.dart';

void main() {
  late int petLoads;
  late List<String> shared;

  Future<void> open(WidgetTester tester, FakeHousehold household) async {
    petLoads = 0;
    shared = [];
    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        currentUserIdProvider.overrideWith((ref) => Stream.value('u1')),
        householdRepositoryProvider.overrideWithValue(household),
        textSharerProvider.overrideWithValue((text) async => shared.add(text)),
        petsProvider.overrideWith((ref) async {
          petLoads++;
          return [];
        }),
        favoriteVetsProvider.overrideWith((ref) async => []),
      ],
    );
    addTearDown(container.dispose);
    // The home screen behind, which has to follow.
    container.listen(petsProvider, (_, _) {});
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Scaffold(body: SingleChildScrollView(child: HouseholdSection())),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('an invitation is a code to send', (tester) async {
    final household = FakeHousehold();
    await open(tester, household);
    expect(find.text('Quitter le foyer'), findsNothing);

    await tester.tap(find.text("Inviter quelqu'un"));
    await tester.pumpAndSettle();
    expect(find.text('ABCD-EFGH'), findsOneWidget);
    await tester.tap(find.text('Envoyer le code'));

    expect(shared.single, contains('ABCD-EFGH'));
  });

  testWidgets('joining shows who is there and loads their pets', (tester) async {
    final household = FakeHousehold();
    await open(tester, household);

    await tester.tap(find.text('Rejoindre un foyer'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'abcd');
    await tester.tap(find.text('Rejoindre'));
    await tester.pump();
    expect(find.text('Vérifie le code : il compte 8 lettres et chiffres.'), findsOneWidget);
    expect(household.calls, isEmpty);

    await tester.enterText(find.byType(TextField), 'abcd-efgh');
    await tester.tap(find.text('Rejoindre'));
    await tester.pumpAndSettle();

    expect(household.calls, ['rejoint abcd-efgh']);
    expect(find.text('Alix'), findsOneWidget);
    expect(find.text('Toi'), findsOneWidget);
    expect(petLoads, 2);
  });

  testWidgets('a refused code says why, and the form stays open', (tester) async {
    final household = FakeHousehold();
    await open(tester, household);
    await tester.tap(find.text('Rejoindre un foyer'));
    await tester.pumpAndSettle();

    household.failure = const RejectedInvitation("Ce code n'existe pas.");
    await tester.enterText(find.byType(TextField), 'ABCDEFGH');
    await tester.tap(find.text('Rejoindre'));
    await tester.pumpAndSettle();

    expect(find.text("Ce code n'existe pas."), findsOneWidget);
    expect(find.text('ABCDEFGH'), findsOneWidget);
    expect(petLoads, 1);
  });

  testWidgets('leaving asks first, then the pets of others go away', (tester) async {
    final household = FakeHousehold([
      (userId: 'u1', firstName: 'Camille'),
      (userId: 'u2', firstName: null),
    ]);
    await open(tester, household);
    expect(find.text('Sans prénom'), findsOneWidget);

    await tester.tap(find.text('Quitter le foyer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(household.calls, isEmpty);

    await tester.tap(find.text('Quitter le foyer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quitter'));
    await tester.pumpAndSettle();

    expect(household.calls, ['départ']);
    expect(find.text('Rejoindre un foyer'), findsOneWidget);
    expect(petLoads, 2);
  });

  testWidgets('without a connection, it can be tried again', (tester) async {
    final household = FakeHousehold()..failure = ClientException('offline');
    await open(tester, household);
    expect(find.textContaining('Impossible de contacter le serveur'), findsOneWidget);

    household.failure = null;
    await tester.tap(find.text('Réessayer'));
    await tester.pumpAndSettle();

    expect(find.text('Rejoindre un foyer'), findsOneWidget);
  });
}
