import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pawfolio/formatting.dart';
import 'package:pawfolio/models/care_routine.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/providers/current_user_id_provider.dart';
import 'package:pawfolio/providers/household_provider.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/providers/reminders_provider.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/screens/pet_detail/pet_detail_screen.dart';
import 'package:pawfolio/screens/records/care_routines_screen.dart';
import 'package:pawfolio/screens/reminders/reminders_screen.dart';

import '../due_item.dart';
import '../fake_household.dart';
import '../fake_records.dart';

CareRoutine _nails({int from = 0, int? done, String? by, String id = 'c1'}) => CareRoutine(
  id: id,
  petId: 'p1',
  kind: CareKind.nails,
  rhythm: CareKind.nails.usual,
  dueFrom: inDays(from),
  doneOn: done == null ? null : inDays(done),
  doneBy: by,
);

void main() {
  late FakeRecords records;
  late FakeHousehold household;

  setUp(() {
    records = FakeRecords();
    household = FakeHousehold([
      (userId: 'u1', firstName: 'Camille'),
      (userId: 'u2', firstName: 'Alix'),
    ]);
  });

  Future<void> open(
    WidgetTester tester, {
    String species = 'dog',
    String at = '/pets/p1/soins',
    DateTime? diedOn,
  }) async {
    tester.view
      ..physicalSize = const Size(400, 1900)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          ...records.overrides,
          currentUserIdProvider.overrideWith((ref) => Stream.value('u1')),
          householdRepositoryProvider.overrideWithValue(household),
          petsProvider.overrideWith(
            (ref) async => [
              Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: species, diedOn: diedOn),
            ],
          ),
          // As the app works them out.
          upcomingRemindersProvider.overrideWith(
            (ref) async => [
              for (final routine in records.routines.rows)
                DueItem.routine(routine, petName: 'Rex'),
            ],
          ),
        ],
        child: MaterialApp.router(
          routerConfig: GoRouter(
            initialLocation: at,
            routes: [
              GoRoute(
                path: '/pets/:id',
                builder: (_, _) => const PetDetailScreen(petId: 'p1'),
                routes: [
                  GoRoute(path: 'soins', builder: (_, _) => const CareRoutinesScreen(petId: 'p1')),
                ],
              ),
              GoRoute(path: '/reminders', builder: (_, _) => const RemindersScreen()),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  testWidgets('added in two taps, done in one, and taken back', (tester) async {
    await open(tester);
    expect(find.text('Aucun soin courant'), findsOneWidget);

    await tap(tester, 'Ajouter');
    expect(find.text('Litière'), findsNothing);
    await tap(tester, 'Enregistrer');
    expect(find.text('Choisis un soin.'), findsOneWidget);
    await tap(tester, 'Griffes');
    expect(find.textContaining('Coupe seulement la pointe'), findsOneWidget);
    expect(find.text("À faire dès aujourd'hui"), findsOneWidget);
    await tap(tester, 'Enregistrer');
    final saved = records.routines.rows.single;
    expect((saved.kind, saved.rhythm), (CareKind.nails, CareKind.nails.usual));
    expect(saved.nextOn, inDays(0));
    expect(find.text('Chaque mois'), findsOneWidget);
    expect(find.text("Aujourd'hui"), findsOneWidget);

    await tap(tester, 'Fait');
    expect(records.routines.rows.single.doneOn, inDays(0));
    expect(records.routines.rows.single.doneBy, 'u1');
    expect(find.text("Griffes : c'est noté pour Rex."), findsOneWidget);
    expect(find.text("Chaque mois · fait aujourd'hui par toi"), findsOneWidget);
    // Once is enough.
    expect(find.text('Fait'), findsNothing);

    await tap(tester, 'Annuler');
    expect(records.routines.rows.single.doneOn, isNull);
    expect(find.text('Fait'), findsOneWidget);
  });

  testWidgets('says who did it last, and says so when it cannot be noted', (tester) async {
    records = FakeRecords(routines: [_nails(from: -90, done: -40, by: 'u2')]);
    await open(tester);
    expect(find.text('Chaque mois · fait il y a 40 jours par Alix'), findsOneWidget);
    records.routines.failure = StateError('down');
    await tap(tester, 'Fait');
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.text('Fait'), findsOneWidget);
    // Someone else's name stays on it when only the rhythm changes.
    records.routines.failure = null;
    await tap(tester, 'Griffes');
    await tap(tester, 'Tous les 2 mois');
    await tap(tester, 'Enregistrer');
    final saved = records.routines.rows.single;
    expect(saved.doneBy, 'u2');
    expect(saved.nextOn, addMonths(inDays(-40), 2));
  });

  testWidgets('another one has a name, and its own rhythm', (tester) async {
    await open(tester, species: 'cat');
    await tap(tester, 'Ajouter');
    await tap(tester, 'Litière');
    // That of a litter box, until another one is chosen.
    await tap(tester, 'Autre');
    await tap(tester, 'Enregistrer');
    expect(find.text("Dis de quel soin il s'agit."), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Nettoyer les yeux');
    await tap(tester, 'Un jour sur deux');
    // Its rhythm is the user's from now on.
    await tap(tester, 'Dents');
    await tap(tester, 'Autre');
    await tap(tester, 'Enregistrer');
    final saved = records.routines.rows.single;
    expect((saved.label, saved.rhythm), ('Nettoyer les yeux', (every: 2, unit: CareUnit.day)));
    expect(find.text('Nettoyer les yeux'), findsOneWidget);
  });

  testWidgets('among the reminders, it is done in one tap and is never late', (tester) async {
    records = FakeRecords(routines: [_nails(from: -5)]);
    await open(tester, at: '/reminders');
    expect(find.textContaining('retard'), findsNothing);
    expect(find.textContaining('prévu il y a 5 jours', findRichText: true), findsOneWidget);
    await tap(tester, 'Griffes');
    await tap(tester, 'Reporter');
    await tap(tester, "D'une semaine");
    expect(records.routines.rows.single.dueFrom, inDays(7));
    await tap(tester, 'Annuler');
    expect(records.routines.rows.single.nextOn, inDays(-5));
    await tap(tester, 'Fait');
    expect(records.routines.rows.single.doneOn, inDays(0));
  });

  testWidgets('no longer reminded of, it is gone, and comes back', (tester) async {
    records = FakeRecords(routines: [_nails(from: -5)]);
    await open(tester, at: '/reminders');
    await tester.longPress(find.text('Griffes'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Coupe seulement la pointe'), findsOneWidget);
    await tap(tester, 'Ne plus me le rappeler');
    expect(records.routines.rows, isEmpty);
    expect(find.text('Aucun rappel à venir'), findsOneWidget);
    await tap(tester, 'Annuler');
    expect(records.routines.rows.single.toJson(), _nails(from: -5).toJson());
  });

  testWidgets('has its place on the page of the pet, until it dies', (tester) async {
    records = FakeRecords(routines: [_nails(from: -5), _nails(id: 'c2', from: 3)]);
    await open(tester, at: '/pets/p1');
    expect(find.text("Griffes, aujourd'hui"), findsOneWidget);
    await tap(tester, 'Soins courants');
    expect(find.byType(CareRoutinesScreen), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await open(tester, at: '/pets/p1', diedOn: inDays(-1));
    expect(find.text('Soins courants'), findsNothing);
  });
}
