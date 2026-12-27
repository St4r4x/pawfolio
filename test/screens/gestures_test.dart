import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/formatting.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/models/treatment.dart';
import 'package:pawfolio/models/vaccination.dart';
import 'package:pawfolio/models/vet_visit.dart';
import 'package:pawfolio/models/weight_entry.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/providers/reminders_provider.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/screens/records/treatments_screen.dart';
import 'package:pawfolio/screens/records/vaccinations_screen.dart';
import 'package:pawfolio/screens/records/weight_screen.dart';
import 'package:pawfolio/screens/reminders/reminders_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../due_item.dart';
import '../fake_records.dart';
import '../golden/sample_app.dart';

void main() {
  late FakeRecords records;
  late List<DueItem> Function() reminders;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    records = FakeRecords(
      vaccinations: [
        Vaccination(
          id: 'v1',
          petId: 'p1',
          name: 'Rage',
          dateAdministered: inDays(-370),
          nextDueDate: inDays(-5),
        ),
        Vaccination(
          id: 'v2',
          petId: 'p1',
          name: 'Leptospirose',
          dateAdministered: inDays(-400),
        ),
      ],
      treatments: [
        Treatment(
          id: 't1',
          petId: 'p1',
          type: 'antibiotic',
          name: 'Amoxicilline',
          dateGiven: inDays(-3),
          lastDay: inDays(3),
          doseTimes: const [TimeOfDay(hour: 0, minute: 0)],
        ),
      ],
      weights: [
        WeightEntry(id: 'w2', petId: 'p1', recordedAt: inDays(-1), weightKg: 32),
        WeightEntry(id: 'w1', petId: 'p1', recordedAt: inDays(-40), weightKg: 31),
      ],
      vetVisits: [VetVisit(id: 'r1', petId: 'p1', visitDate: inDays(3), reason: 'Contrôle')],
    );
    reminders = () => [dueItem('Rage', inDays(-5), recordId: 'v1')];
  });

  Future<void> pump(WidgetTester tester, Widget screen) async {
    tester.view
      ..physicalSize = const Size(400, 1000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          petsProvider.overrideWith(
            (ref) async => [const Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: 'dog')],
          ),
          upcomingRemindersProvider.overrideWith((ref) async => reminders()),
          ...records.overrides,
        ],
        child: MaterialApp(home: screen),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> slide(WidgetTester tester, String text, double distance) async {
    await tester.drag(find.text(text), Offset(distance, 0));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  group('a reminder', () {
    testWidgets('slid to the right opens the form of what is done', (tester) async {
      await pump(tester, const RemindersScreen());

      await slide(tester, 'Rage', 250);
      expect(find.text('Enregistrer'), findsOneWidget);
      reminders = () => [];
      await tap(tester, 'Enregistrer');

      expect(records.vaccinations.renewed, ['v1']);
      expect(find.text("Rage : c'est noté pour Rex."), findsOneWidget);
      expect(find.text('Rage'), findsNothing);
    });

    testWidgets('slid to the left asks until when', (tester) async {
      await pump(tester, const RemindersScreen());

      await slide(tester, 'Rage', -250);
      await tap(tester, "D'un jour");

      expect(records.vaccinations.snoozes, [('v1', inDays(1))]);
      expect(find.text('Rappel reporté au ${dayMonth(inDays(1))}'), findsOneWidget);
    });

    testWidgets('that is a dose is given in one move, and can be taken back', (tester) async {
      reminders = () => [
        ?DueItem.nextDose(records.treatments.rows.single, petName: 'Rex', now: DateTime.now()),
      ];
      await pump(tester, const RemindersScreen());
      final dose = reminders().single.dose!;

      await slide(tester, 'Amoxicilline', 250);
      expect(records.treatments.rows.single.given.keys, [(day: dose.day, number: dose.number)]);

      await tap(tester, 'Annuler');
      expect(records.treatments.rows.single.given, isEmpty);
      expect(find.text('Amoxicilline'), findsOneWidget);
    });

    testWidgets('for an appointment does not slide', (tester) async {
      reminders = () => [
        dueItem('Contrôle', inDays(3), source: ReminderSource.vetVisit, recordId: 'r1'),
      ];
      await pump(tester, const RemindersScreen());
      final before = tester.getTopLeft(find.text('Contrôle'));

      await slide(tester, 'Contrôle', 250);
      await slide(tester, 'Contrôle', -250);

      expect(tester.getTopLeft(find.text('Contrôle')), before);
      expect(find.text('Enregistrer'), findsNothing);
    });

    testWidgets('held down says when it was last done, and opens its record', (tester) async {
      await pump(tester, const RemindersScreen());

      await tester.longPress(find.text('Rage'));
      await tester.pumpAndSettle();
      expect(find.text('La dernière fois'), findsOneWidget);
      expect(find.text('il y a 1 an'), findsOneWidget);

      await tap(tester, 'Modifier le vaccin');
      expect(find.text('Supprimer ce vaccin'), findsOneWidget);
    });
  });

  testWidgets('sliding is explained until the user has read it', (tester) async {
    await pump(tester, const RemindersScreen());
    expect(find.text('Plus vite avec les doigts'), findsOneWidget);

    await tap(tester, 'Compris');
    expect(find.text('Plus vite avec les doigts'), findsNothing);
    expect((await SharedPreferences.getInstance()).getBool('gestures_known'), isTrue);

    await tester.pumpWidget(const SizedBox());
    await pump(tester, const RemindersScreen());
    expect(find.text('Plus vite avec les doigts'), findsNothing);
  });

  testWidgets('it is no longer explained to someone who found out', (tester) async {
    await pump(tester, const RemindersScreen());

    await slide(tester, 'Rage', -250);
    await tester.tapAt(const Offset(200, 20));
    await tester.pumpAndSettle();

    expect(find.text('Rage'), findsOneWidget);
    expect(find.text('Plus vite avec les doigts'), findsNothing);
  });

  group('a record', () {
    testWidgets('slid to the left is deleted, and can be brought back', (tester) async {
      await pump(tester, const VaccinationsScreen(petId: 'p1'));

      await slide(tester, 'Leptospirose', -250);
      expect(records.vaccinations.rows.map((it) => it.id), ['v1']);
      expect(find.text('Leptospirose'), findsNothing);

      await tap(tester, 'Annuler');
      expect(records.vaccinations.rows, hasLength(2));
      expect(find.text('Leptospirose'), findsOneWidget);
    });

    testWidgets('comes back when it could not be deleted', (tester) async {
      await pump(tester, const VaccinationsScreen(petId: 'p1'));
      final before = tester.getTopLeft(find.text('Leptospirose'));
      records.vaccinations.failure = Exception('boom');

      await slide(tester, 'Leptospirose', -250);

      expect(tester.getTopLeft(find.text('Leptospirose')), before);
      expect(find.byType(SnackBar), findsOneWidget);
      expect(records.vaccinations.rows, hasLength(2));
    });

    testWidgets('held down can be changed, or deleted', (tester) async {
      await pump(tester, const WeightScreen(petId: 'p1'));

      await tester.longPress(find.text('32 kg').last);
      await tester.pumpAndSettle();
      expect(find.text('+1 kg en 39 jours'), findsOneWidget);

      await tap(tester, 'Supprimer');
      expect(records.weights.rows.map((it) => it.id), ['w1']);

      await tester.longPress(find.text('31 kg').last);
      await tester.pumpAndSettle();
      await tap(tester, 'Modifier');
      expect(find.text('Supprimer cette pesée'), findsOneWidget);
    });

    testWidgets('that is an old course can be started again', (tester) async {
      records.treatments.rows
        ..clear()
        ..add(
          Treatment(
            id: 't0',
            petId: 'p1',
            type: 'antibiotic',
            name: 'Amoxicilline',
            dateGiven: inDays(-40),
            lastDay: inDays(-34),
            doseTimes: const [TimeOfDay(hour: 8, minute: 0)],
          ),
        );
      await pump(tester, const TreatmentsScreen(petId: 'p1'));

      await slide(tester, 'Amoxicilline', 250);

      expect(find.text('Enregistrer'), findsOneWidget);
      expect(records.treatments.rows, hasLength(1));
    });
  });

  testWidgets('the months of the calendar turn under the finger', (tester) async {
    await pump(tester, const RemindersScreen());
    await tester.tap(find.byTooltip('Voir le calendrier'));
    await tester.pumpAndSettle();
    final now = DateTime.now();
    final month = find.text(capitalized(monthLabel(now)));
    final next = find.text(capitalized(monthLabel(DateTime(now.year, now.month + 1))));
    expect(month, findsOneWidget);

    await tester.fling(find.text('15').first, const Offset(-200, 0), 1000);
    await tester.pumpAndSettle();
    expect(next, findsOneWidget);
    expect(month, findsNothing);

    await tester.fling(find.text('15').first, const Offset(200, 0), 1000);
    await tester.pumpAndSettle();
    expect(month, findsOneWidget);
  });

  group('in the whole app', () {
    setUpAll(prepareSampleApp);

    testWidgets('a pet held down is shared above the tabs', (tester) async {
      final (home, hold) = heldScreens['geste_animal']!;
      await openSampleApp(tester, home, gesture: hold);

      await tester.tap(find.text('Partager le carnet'));
      await tester.pumpAndSettle();

      expect(find.text('Exporter en PDF').hitTestable(), findsOneWidget);
      expect(find.text('Profil').hitTestable(), findsNothing);
    });
  });

  testWidgets('pulling a page down loads its records again', (tester) async {
    await pump(tester, const VaccinationsScreen(petId: 'p1'));
    records.vaccinations.rows.add(
      Vaccination(id: 'v3', petId: 'p1', name: 'Typhus', dateAdministered: inDays(-2)),
    );

    await tester.fling(find.text('Leptospirose'), const Offset(0, 400), 1200);
    await tester.pumpAndSettle();

    expect(find.text('Typhus'), findsOneWidget);
  });
}
