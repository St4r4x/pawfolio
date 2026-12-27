import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/models/treatment.dart';
import 'package:pawfolio/models/vaccination.dart';
import 'package:pawfolio/models/vet_visit.dart';
import 'package:pawfolio/models/weight_entry.dart';
import 'package:pawfolio/providers/reminders_provider.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/screens/records/treatments_screen.dart';
import 'package:pawfolio/screens/records/vaccinations_screen.dart';
import 'package:pawfolio/screens/records/vet_visits_screen.dart';
import 'package:pawfolio/screens/records/weight_screen.dart';
import 'package:pawfolio/widgets/record_tile.dart';

import '../fake_records.dart';

void main() {
  late FakeRecords records;
  late int reminderFetches;

  setUp(() {
    records = FakeRecords(
      vaccinations: [
        Vaccination(
          id: 'v1',
          petId: 'p1',
          name: 'Rage',
          dateAdministered: DateTime(2024),
          nextDueDate: DateTime(2025),
          snoozedUntil: DateTime(2025, 1, 8),
          notes: 'Bien toléré',
        ),
      ],
      treatments: [
        Treatment(
          id: 't1',
          petId: 'p1',
          type: 'dewormer',
          name: 'Milbemax',
          dateGiven: DateTime(2024),
          nextDueDate: DateTime(2025),
        ),
      ],
      vetVisits: [VetVisit(id: 'r1', petId: 'p1', visitDate: DateTime(2024), reason: 'Contrôle')],
      weights: [WeightEntry(id: 'w1', petId: 'p1', weightKg: 12.5, recordedAt: DateTime(2024))],
    );
    reminderFetches = 0;
  });

  Future<void> pumpScreen(WidgetTester tester, Widget screen) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...records.overrides,
          upcomingRemindersProvider.overrideWith((ref) async {
            reminderFetches++;
            return <DueItem>[];
          }),
        ],
        child: MaterialApp(
          home: Consumer(
            builder: (context, ref, _) {
              // The app keeps this one alive through reminderSyncProvider.
              ref.watch(upcomingRemindersProvider);
              return screen;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  final screens =
      <
        String,
        ({Widget screen, List<Object> Function() rows, String shown, String delete})
      >{
    'Vaccin supprimé': (
      screen: const VaccinationsScreen(petId: 'p1'),
      rows: () => records.vaccinations.rows,
      shown: 'Rage',
      delete: 'Supprimer ce vaccin',
    ),
    'Traitement supprimé': (
      screen: const TreatmentsScreen(petId: 'p1'),
      rows: () => records.treatments.rows,
      shown: 'Milbemax',
      delete: 'Supprimer ce traitement',
    ),
    'Rendez-vous supprimé': (
      screen: const VetVisitsScreen(petId: 'p1'),
      rows: () => records.vetVisits.rows,
      shown: 'Contrôle',
      delete: 'Supprimer ce rendez-vous',
    ),
    'Pesée supprimée': (
      screen: const WeightScreen(petId: 'p1'),
      rows: () => records.weights.rows,
      shown: '1er janv. 2024',
      delete: 'Supprimer cette pesée',
    ),
  };

  for (final MapEntry(key: message, value: record) in screens.entries) {
    testWidgets('$message: gone from the list, and back with "Annuler"', (tester) async {
      await pumpScreen(tester, record.screen);
      final original = record.rows().single;

      await tapAndSettle(tester, find.byType(RecordTile));
      await tapAndSettle(tester, find.byTooltip("Plus d'actions"));
      await tapAndSettle(tester, find.text(record.delete));

      expect(record.rows(), isEmpty);
      expect(find.text(record.shown), findsNothing);
      expect(find.text(message), findsOneWidget);
      expect(reminderFetches, 2);

      await tapAndSettle(tester, find.text('Annuler'));

      expect(record.rows(), [original]);
      expect(find.text(record.shown), findsOneWidget);
      expect(reminderFetches, 3);
    });
  }

  testWidgets('the undo message goes away on its own', (tester) async {
    await pumpScreen(tester, const VaccinationsScreen(petId: 'p1'));
    await tapAndSettle(tester, find.byType(RecordTile));
    await tapAndSettle(tester, find.byTooltip("Plus d'actions"));
    await tapAndSettle(tester, find.text('Supprimer ce vaccin'));
    expect(find.text('Vaccin supprimé'), findsOneWidget);

    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();

    expect(find.text('Vaccin supprimé'), findsNothing);
  });

  testWidgets('undo still works after leaving the page', (tester) async {
    await pumpScreen(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const VaccinationsScreen(petId: 'p1')),
          ),
          child: const Text('Ouvrir'),
        ),
      ),
    );
    await tapAndSettle(tester, find.text('Ouvrir'));
    await tapAndSettle(tester, find.byType(RecordTile));
    await tapAndSettle(tester, find.byTooltip("Plus d'actions"));
    await tapAndSettle(tester, find.text('Supprimer ce vaccin'));
    final undo = tester.widget<SnackBarAction>(find.byType(SnackBarAction));
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();

    undo.onPressed();
    await tester.pumpAndSettle();

    expect(records.vaccinations.rows.single.notes, 'Bien toléré');
  });

  testWidgets('a failed deletion keeps the sheet open with a readable message', (tester) async {
    records.vaccinations.failure = Exception('PGRST301');
    await pumpScreen(tester, const VaccinationsScreen(petId: 'p1'));

    await tapAndSettle(tester, find.byType(RecordTile));
    await tapAndSettle(tester, find.byTooltip("Plus d'actions"));
    await tapAndSettle(tester, find.text('Supprimer ce vaccin'));

    expect(records.vaccinations.rows, hasLength(1));
    expect(find.text('Une erreur est survenue, réessaie.'), findsOneWidget);
    expect(find.text('Enregistrer'), findsOneWidget);
  });

  testWidgets('a failed save keeps the sheet open with a readable message', (tester) async {
    records.vetVisits.failure = Exception('PGRST301');
    await pumpScreen(tester, const VetVisitsScreen(petId: 'p1'));

    await tapAndSettle(tester, find.byType(RecordTile));
    await tapAndSettle(tester, find.text('Enregistrer'));

    expect(find.text('Une erreur est survenue, réessaie.'), findsOneWidget);
    expect(find.textContaining('PGRST301'), findsNothing);
  });

  testWidgets('saving a vaccination reloads the reminders', (tester) async {
    await pumpScreen(tester, const VaccinationsScreen(petId: 'p1'));

    await tapAndSettle(tester, find.text('Ajouter'));
    // There is nothing to delete yet.
    expect(find.byTooltip("Plus d'actions"), findsNothing);
    await tester.enterText(find.byType(TextField).first, 'CHPPiL');
    await tapAndSettle(tester, find.text('Enregistrer'));

    expect(records.vaccinations.rows, hasLength(2));
    expect(reminderFetches, 2);
  });

  testWidgets('a vaccination reminder can be removed', (tester) async {
    await pumpScreen(tester, const VaccinationsScreen(petId: 'p1'));

    await tapAndSettle(tester, find.byType(RecordTile));
    await tapAndSettle(tester, find.text('Aucun'));
    expect(find.text('Pas de rappel'), findsOneWidget);
    await tapAndSettle(tester, find.text('Enregistrer'));

    expect(records.vaccinations.rows.single.nextDueDate, isNull);
    expect(records.vaccinations.rows.single.snoozedUntil, isNull);
  });

  testWidgets('a postponed reminder stays postponed when something else is changed', (
    tester,
  ) async {
    await pumpScreen(tester, const VaccinationsScreen(petId: 'p1'));

    await tapAndSettle(tester, find.byType(RecordTile));
    await tester.enterText(find.widgetWithText(TextField, 'Bien toléré'), 'Lot A12');
    await tapAndSettle(tester, find.text('Enregistrer'));

    expect(records.vaccinations.rows.single.snoozedUntil, DateTime(2025, 1, 8));
  });

  testWidgets('a treatment reminder can be removed', (tester) async {
    await pumpScreen(tester, const TreatmentsScreen(petId: 'p1'));

    await tapAndSettle(tester, find.byType(RecordTile));
    await tapAndSettle(tester, find.text('Aucun'));
    await tapAndSettle(tester, find.text('Enregistrer'));

    expect(records.treatments.rows.single.nextDueDate, isNull);
  });

  testWidgets('a form left incomplete says what is missing and saves nothing', (tester) async {
    await pumpScreen(tester, const VaccinationsScreen(petId: 'p1'));
    await tapAndSettle(tester, find.text('Ajouter'));
    await tapAndSettle(tester, find.text('Enregistrer'));

    expect(find.text('Indique le nom du vaccin.'), findsOneWidget);
    expect(records.vaccinations.rows, hasLength(1));
  });

  testWidgets('a weight has to be a positive number', (tester) async {
    await pumpScreen(tester, const WeightScreen(petId: 'p1'));
    await tapAndSettle(tester, find.text('Ajouter'));

    for (final typed in ['', 'lourd', '0', '-3']) {
      await tester.enterText(find.byType(TextField), typed);
      await tapAndSettle(tester, find.text('Enregistrer'));
      expect(find.text('Indique un poids, par exemple 4,2.'), findsOneWidget, reason: typed);
    }
    expect(records.weights.rows, hasLength(1));

    await tester.enterText(find.byType(TextField), '4,2');
    await tapAndSettle(tester, find.text('Enregistrer'));
    expect(records.weights.rows.last.weightKg, 4.2);
  });

  testWidgets('notes can be read, changed and cleared', (tester) async {
    await pumpScreen(tester, const VaccinationsScreen(petId: 'p1'));
    expect(find.textContaining('Bien toléré'), findsOneWidget);

    await tapAndSettle(tester, find.byType(RecordTile));
    await tester.enterText(find.widgetWithText(TextField, 'Bien toléré'), 'Lot A12');
    await tapAndSettle(tester, find.text('Enregistrer'));
    expect(records.vaccinations.rows.single.notes, 'Lot A12');

    await tapAndSettle(tester, find.byType(RecordTile));
    await tester.enterText(find.widgetWithText(TextField, 'Lot A12'), ' ');
    await tapAndSettle(tester, find.text('Enregistrer'));
    expect(records.vaccinations.rows.single.notes, isNull);
  });
}
