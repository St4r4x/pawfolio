import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pawfolio/formatting.dart';
import 'package:pawfolio/heats.dart';
import 'package:pawfolio/models/heat.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/providers/reminders_provider.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/screens/pet_detail/pet_detail_screen.dart';
import 'package:pawfolio/screens/records/heats_screen.dart';

import '../due_item.dart';
import '../fake_records.dart';

Pet _nala({String species = 'dog', String sex = 'female', bool? neutered}) =>
    Pet(id: 'p1', ownerId: 'u1', name: 'Nala', species: species, sex: sex, neutered: neutered);

Heat _heat(String id, int from, [int? to]) => Heat(
  id: id,
  petId: 'p1',
  startedOn: inDays(from),
  endedOn: to == null ? null : inDays(to),
);

void main() {
  late FakeRecords records;
  setUp(() => records = FakeRecords());

  Future<void> open(WidgetTester tester, {Pet? pet, String at = '/pets/p1/chaleurs'}) async {
    tester.view
      ..physicalSize = const Size(400, 1900)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          ...records.overrides,
          petsProvider.overrideWith((ref) async => [pet ?? _nala()]),
          upcomingRemindersProvider.overrideWith((ref) async => <DueItem>[]),
        ],
        child: MaterialApp.router(
          routerConfig: GoRouter(
            initialLocation: at,
            routes: [
              GoRoute(
                path: '/pets/:id',
                builder: (_, _) => const PetDetailScreen(petId: 'p1'),
                routes: [
                  GoRoute(path: 'chaleurs', builder: (_, _) => const HeatsScreen(petId: 'p1')),
                ],
              ),
              GoRoute(path: '/urgence', builder: (_, _) => const Text('La page Urgence')),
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

  testWidgets('noted the first day, over in one tap, then watched', (tester) async {
    await open(tester);
    expect(find.text('Rien de noté'), findsOneWidget);
    await tap(tester, 'Ajouter');
    await tap(tester, 'Enregistrer');
    expect(find.text("En chaleurs depuis aujourd'hui"), findsOneWidget);
    expect(find.text('À surveiller pendant deux mois'), findsNothing);

    await tap(tester, "C'est fini");
    expect(records.heats.rows.single.endedOn, isNotNull);
    final next = inDays(7 * 30);
    expect(find.text('Prochaines vers ${monthLabel(next)}'), findsOneWidget);
    await tap(tester, 'Urgence');
    expect(find.text('La page Urgence'), findsOneWidget);
  });

  testWidgets('says so when the end could not be noted', (tester) async {
    records = FakeRecords(heats: [_heat('h1', -10)]);
    await open(tester);
    expect(find.text('En chaleurs depuis 10 jours'), findsOneWidget);
    records.heats.failure = StateError('down');
    await tap(tester, "C'est fini");
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.text("C'est fini"), findsOneWidget);
  });

  testWidgets('follows her own rhythm, and says when she is late', (tester) async {
    records = FakeRecords(heats: [_heat('h2', -100, -80), _heat('h1', -280, -262)]);
    await open(tester);
    expect(find.text('Les siennes reviennent tous les 6 mois environ.'), findsOneWidget);
    expect(find.text('À surveiller pendant deux mois'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    records = FakeRecords(heats: [_heat('h2', -250, -230), _heat('h1', -430, -410)]);
    await open(tester);
    expect(find.textContaining('Attendues depuis '), findsOneWidget);
    expect(find.textContaining('parles-en à ton véto'), findsOneWidget);
  });

  testWidgets('no date is given for a cat', (tester) async {
    records = FakeRecords(heats: [_heat('h1', -90, -85)]);
    await open(tester, pet: _nala(species: 'cat'));
    expect(find.text('Dernières le ${shortDate(inDays(-90))}'), findsOneWidget);
    expect(find.textContaining('toutes les 2 à 3 semaines'), findsOneWidget);
    expect(find.textContaining('Prochaines'), findsNothing);
  });

  testWidgets('the end can be taken away, and cannot come first', (tester) async {
    final wrong = _heat('h1', -10, -12);
    records = FakeRecords(heats: [wrong]);
    await open(tester);
    await tap(tester, capitalized(wrong.periodLabel()));
    await tap(tester, 'Enregistrer');
    expect(find.text('La fin est avant le premier jour.'), findsOneWidget);
    await tester.tap(find.byTooltip('Enlever la date'));
    await tester.pumpAndSettle();
    await tap(tester, 'Enregistrer');
    expect(records.heats.rows.single.endedOn, isNull);
  });

  testWidgets('only the page of a female that may be concerned leads to it', (tester) async {
    Future<void> openPage(Pet pet) async {
      await tester.pumpWidget(const SizedBox());
      await open(tester, pet: pet, at: '/pets/p1');
    }

    await openPage(_nala());
    expect(find.text('Dates et prochaine période'), findsOneWidget);
    await tap(tester, 'Ajouter');
    expect(find.text('Des chaleurs'), findsOneWidget);
    for (final pet in [
      _nala(neutered: true),
      _nala(sex: 'male'),
      _nala(species: 'rabbit'),
    ]) {
      await openPage(pet);
      expect(find.text('Chaleurs'), findsNothing);
      await tap(tester, 'Ajouter');
      expect(find.text('Des chaleurs'), findsNothing);
    }

    // Neutered since: what was noted stays, without anything to expect.
    records = FakeRecords(heats: [_heat('h1', -40, -20)]);
    await openPage(_nala(neutered: true));
    await tap(tester, 'Dernières le ${shortDate(inDays(-40))}');
    expect(find.textContaining('Prochaines'), findsNothing);
    expect(find.text('À surveiller pendant deux mois'), findsNothing);
  });
}
