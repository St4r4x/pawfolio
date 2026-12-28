import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/models/treatment.dart';
import 'package:pawfolio/models/vaccination.dart';
import 'package:pawfolio/providers/clock_provider.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/providers/reminders_provider.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/screens/first_year/first_year_screen.dart';
import 'package:pawfolio/screens/pet_detail/pet_detail_screen.dart';
import 'package:pawfolio/screens/records/treatment_form.dart';
import 'package:pawfolio/screens/records/vet_visit_form.dart';
import 'package:pawfolio/widgets/date_field.dart';
import 'package:pawfolio/widgets/record_tile.dart';

import '../fake_records.dart';

void main() {
  // The forms start from today, whatever the clock of the app says.
  final today = DateUtils.dateOnly(DateTime.now());
  DateTime daysAgo(int days) => DateTime(today.year, today.month, today.day - days);
  DateTime inDays(int days) => daysAgo(-days);

  late FakeRecords records;

  setUp(() => records = FakeRecords());

  Pet puppy({int daysOld = 84, String species = 'dog', bool hasAge = true}) => Pet(
    id: 'p1',
    ownerId: 'u1',
    name: 'Pixel',
    species: species,
    birthDate: hasAge ? daysAgo(daysOld) : null,
  );

  Future<void> open(WidgetTester tester, Pet? pet, {String at = '/pets/p1/premiere-annee'}) async {
    tester.view
      ..physicalSize = const Size(400, 3600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...records.overrides,
          clockProvider.overrideWithValue(() => today),
          petsProvider.overrideWith((ref) async => [?pet]),
          upcomingRemindersProvider.overrideWith((ref) async => <DueItem>[]),
        ],
        child: MaterialApp.router(
          routerConfig: GoRouter(
            initialLocation: at,
            routes: [
              GoRoute(path: '/pets/p1', builder: (_, _) => const PetDetailScreen(petId: 'p1')),
              GoRoute(
                path: '/pets/p1/premiere-annee',
                builder: (_, _) => const FirstYearScreen(petId: 'p1'),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapOn(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Vaccination shot(int daysAgoGiven, {DateTime? next}) => Vaccination(
    id: 'v$daysAgoGiven',
    petId: 'p1',
    name: 'CHPPiL',
    dateAdministered: daysAgo(daysAgoGiven),
    nextDueDate: next,
  );

  group('the way there', () {
    testWidgets("is on a puppy's page, with what comes next", (tester) async {
      await open(tester, puppy(), at: '/pets/p1');
      expect(find.text('Vaccins : à vérifier'), findsOneWidget);

      await tapOn(tester, find.text('Sa première année'));
      expect(find.byType(FirstYearScreen), findsOneWidget);
      expect(find.text('Pixel a 12\u00a0semaines'), findsOneWidget);
    });

    testWidgets("isn't on the page of any other pet", (tester) async {
      for (final pet in [puppy(daysOld: 900), puppy(species: 'rabbit'), puppy(hasAge: false)]) {
        await open(tester, pet, at: '/pets/p1');
        expect(find.text('Pixel'), findsWidgets);
        expect(find.text('Sa première année'), findsNothing);
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  testWidgets('its address says why there is nothing for an adult, or without an age', (
    tester,
  ) async {
    await open(tester, puppy(daysOld: 900));
    expect(find.textContaining("jusqu'à un an"), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await open(tester, puppy(hasAge: false));
    expect(find.textContaining('Ajoute la date de naissance de Pixel'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await open(tester, null);
    expect(find.text("Cet animal n'existe plus"), findsOneWidget);
  });

  testWidgets('a dose noted there comes with the date of the next one', (tester) async {
    records.vaccinations.rows.add(shot(28));
    await open(tester, puppy());
    expect(find.text('La suite de ses vaccins'), findsOneWidget);

    await tapOn(tester, find.text('Noter une dose'));
    // Four weeks from now it is sixteen weeks old, and that is four weeks from the last one too.
    expect(find.textContaining("jusqu'à ses 16 semaines"), findsWidgets);
    await tapOn(tester, find.text('Enregistrer'));

    final added = records.vaccinations.rows.last;
    expect(added.name, 'CHPPiL');
    expect(added.nextDueDate, inDays(28));
    // Two weeks have to pass first.
    expect(find.text('Noter une dose'), findsNothing);
  });

  testWidgets('the date is offered, not imposed, and follows the day of the dose', (tester) async {
    records.vaccinations.rows.add(shot(28));
    await open(tester, puppy());
    await tapOn(tester, find.text('Noter une dose'));
    await tapOn(tester, find.text('Aucun'));
    expect(find.text('Pas de rappel'), findsOneWidget);
    final advised = find.byWidgetPredicate(
      (widget) =>
          widget is ChoiceChip && (widget.label as Text).data!.startsWith('Vers le '),
    );
    await tapOn(tester, advised);
    expect(tester.widget<ChoiceChip>(advised).selected, isTrue);

    // Eleven weeks old that day: the next one is a week sooner too.
    tester.widget<DateField>(find.byType(DateField).first).onChanged(daysAgo(7));
    await tester.pumpAndSettle();
    expect(tester.widget<ChoiceChip>(advised).selected, isTrue);
    await tapOn(tester, find.text('Enregistrer'));
    expect(records.vaccinations.rows.last.dateAdministered, daysAgo(7));
    expect(records.vaccinations.rows.last.nextDueDate, inDays(21));
  });

  testWidgets('no date is offered once it has passed', (tester) async {
    records.vaccinations.rows.add(shot(28));
    await open(tester, puppy());
    await tapOn(tester, find.text('Noter une dose'));
    tester.widget<DateField>(find.byType(DateField).first).onChanged(daysAgo(29));
    await tester.pumpAndSettle();
    expect(find.textContaining("jusqu'à ses 16 semaines"), findsNothing);
  });

  testWidgets('a dewormer is noted from the last one', (tester) async {
    records.treatments.rows.add(
      Treatment(
        id: 't1',
        petId: 'p1',
        type: 'dewormer',
        name: 'Milbemax chiot',
        dateGiven: daysAgo(40),
      ),
    );
    await open(tester, puppy());
    await tapOn(tester, find.text('Noter un vermifuge'));
    expect(find.byType(TreatmentForm), findsOneWidget);
    expect(find.text('Milbemax chiot'), findsWidgets);
  });

  testWidgets('neutering is planned, or noted once it is done', (tester) async {
    await open(tester, puppy(daysOld: 180, species: 'cat'));
    await tapOn(tester, find.text('Noter un rendez-vous'));
    expect(
      find.descendant(of: find.byType(VetVisitForm), matching: find.text('Stérilisation')),
      findsOneWidget,
    );
    await tester.tapAt(const Offset(200, 10));
    await tester.pumpAndSettle();

    await tapOn(tester, find.text("C'est fait"));
    expect(find.text('Numéro de puce'), findsOneWidget);
  });

  testWidgets('what is done has no button', (tester) async {
    records.vaccinations.rows.addAll([shot(150), shot(90)]);
    await open(tester, puppy(daysOld: 205));
    final done = find.ancestor(
      of: find.text('Première dose de ses vaccins'),
      matching: find.byType(TileCard),
    );
    expect(find.descendant(of: done, matching: find.byIcon(Icons.check)), findsWidgets);
    expect(find.descendant(of: done, matching: find.byType(TextButton)), findsNothing);
  });
}
