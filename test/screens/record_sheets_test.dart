import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/models/treatment.dart';
import 'package:pawfolio/models/vaccination.dart';
import 'package:pawfolio/models/vet_visit.dart';
import 'package:pawfolio/models/weight_entry.dart';
import 'package:pawfolio/providers/reminders_provider.dart';
import 'package:pawfolio/providers/treatments_provider.dart';
import 'package:pawfolio/providers/vaccinations_provider.dart';
import 'package:pawfolio/providers/vet_visits_provider.dart';
import 'package:pawfolio/providers/weight_entries_provider.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/repositories/treatments_repository.dart';
import 'package:pawfolio/repositories/vaccinations_repository.dart';
import 'package:pawfolio/repositories/vet_visits_repository.dart';
import 'package:pawfolio/repositories/weight_entries_repository.dart';
import 'package:pawfolio/screens/pet_detail/widgets/treatments_tab.dart';
import 'package:pawfolio/screens/pet_detail/widgets/vaccinations_tab.dart';
import 'package:pawfolio/screens/pet_detail/widgets/vet_visits_tab.dart';
import 'package:pawfolio/screens/pet_detail/widgets/weight_tab.dart';

/// One in-memory table standing in for each of the four repositories.
class _Store<T> {
  _Store(this.rows, this.idOf);

  final List<T> rows;
  final String Function(T) idOf;
  Object? failure;

  Future<List<T>> fetchForPet(String petId) async => [...rows];

  Future<void> create(T row) async {
    if (failure != null) throw failure!;
    rows.add(row);
  }

  Future<void> update(T row) async {
    if (failure != null) throw failure!;
    rows[rows.indexWhere((r) => idOf(r) == idOf(row))] = row;
  }

  Future<void> delete(String id) async {
    if (failure != null) throw failure!;
    rows.removeWhere((row) => idOf(row) == id);
  }
}

class _Vaccinations extends _Store<Vaccination> implements VaccinationsRepository {
  _Vaccinations(List<Vaccination> rows) : super(rows, (row) => row.id);
}

class _Treatments extends _Store<Treatment> implements TreatmentsRepository {
  _Treatments(List<Treatment> rows) : super(rows, (row) => row.id);
}

class _VetVisits extends _Store<VetVisit> implements VetVisitsRepository {
  _VetVisits(List<VetVisit> rows) : super(rows, (row) => row.id);
}

class _WeightEntries extends _Store<WeightEntry> implements WeightEntriesRepository {
  _WeightEntries(List<WeightEntry> rows) : super(rows, (row) => row.id);
}

void main() {
  late _Vaccinations vaccinations;
  late _Treatments treatments;
  late _VetVisits vetVisits;
  late _WeightEntries weights;
  late int reminderFetches;

  setUp(() {
    vaccinations = _Vaccinations([
      Vaccination(
        id: 'v1',
        petId: 'p1',
        name: 'Rage',
        dateAdministered: DateTime(2024),
        nextDueDate: DateTime(2025),
        notes: 'Bien toléré',
      ),
    ]);
    treatments = _Treatments([
      Treatment(
        id: 't1',
        petId: 'p1',
        type: 'dewormer',
        name: 'Milbemax',
        dateGiven: DateTime(2024),
        nextDueDate: DateTime(2025),
      ),
    ]);
    vetVisits = _VetVisits([
      VetVisit(id: 'r1', petId: 'p1', visitDate: DateTime(2024), reason: 'Contrôle'),
    ]);
    weights = _WeightEntries([
      WeightEntry(id: 'w1', petId: 'p1', weightKg: 12.5, recordedAt: DateTime(2024)),
    ]);
    reminderFetches = 0;
  });

  Future<void> pumpTab(WidgetTester tester, Widget tab) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          vaccinationsRepositoryProvider.overrideWithValue(vaccinations),
          treatmentsRepositoryProvider.overrideWithValue(treatments),
          vetVisitsRepositoryProvider.overrideWithValue(vetVisits),
          weightEntriesRepositoryProvider.overrideWithValue(weights),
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
              return tab;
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

  final tabs =
      <
        String,
        ({Widget tab, List<Object> Function() rows, String shown, String delete, bool hasReminder})
      >{
    'Vaccin supprimé': (
      tab: const VaccinationsTab(petId: 'p1'),
      rows: () => vaccinations.rows,
      shown: 'Rage',
      delete: 'Supprimer ce vaccin',
      hasReminder: true,
    ),
    'Traitement supprimé': (
      tab: const TreatmentsTab(petId: 'p1'),
      rows: () => treatments.rows,
      shown: 'Milbemax',
      delete: 'Supprimer ce traitement',
      hasReminder: true,
    ),
    'Rendez-vous supprimé': (
      tab: const VetVisitsTab(petId: 'p1'),
      rows: () => vetVisits.rows,
      shown: 'Contrôle',
      delete: 'Supprimer ce rendez-vous',
      hasReminder: true,
    ),
    'Pesée supprimée': (
      tab: const WeightTab(petId: 'p1'),
      rows: () => weights.rows,
      shown: '12,5 kg',
      delete: 'Supprimer cette pesée',
      hasReminder: false,
    ),
  };

  for (final MapEntry(key: message, value: tab) in tabs.entries) {
    testWidgets('$message: gone from the list, and back with "Annuler"', (tester) async {
      await pumpTab(tester, tab.tab);
      final original = tab.rows().single;

      await tapAndSettle(tester, find.byIcon(Icons.edit_outlined));
      await tapAndSettle(tester, find.text(tab.delete));

      expect(tab.rows(), isEmpty);
      expect(find.text(tab.shown), findsNothing);
      expect(find.text(message), findsOneWidget);
      expect(reminderFetches, tab.hasReminder ? 2 : 1);

      await tapAndSettle(tester, find.text('Annuler'));

      expect(tab.rows(), [original]);
      expect(find.text(tab.shown), findsOneWidget);
      expect(reminderFetches, tab.hasReminder ? 3 : 1);
    });
  }

  testWidgets('the undo message goes away on its own', (tester) async {
    await pumpTab(tester, const VaccinationsTab(petId: 'p1'));
    await tapAndSettle(tester, find.byIcon(Icons.edit_outlined));
    await tapAndSettle(tester, find.text('Supprimer ce vaccin'));
    expect(find.text('Vaccin supprimé'), findsOneWidget);

    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();

    expect(find.text('Vaccin supprimé'), findsNothing);
  });

  testWidgets('undo still works after leaving the page', (tester) async {
    await pumpTab(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const VaccinationsTab(petId: 'p1')),
          ),
          child: const Text('Ouvrir'),
        ),
      ),
    );
    await tapAndSettle(tester, find.text('Ouvrir'));
    await tapAndSettle(tester, find.byIcon(Icons.edit_outlined));
    await tapAndSettle(tester, find.text('Supprimer ce vaccin'));
    final undo = tester.widget<SnackBarAction>(find.byType(SnackBarAction));
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();

    undo.onPressed();
    await tester.pumpAndSettle();

    expect(vaccinations.rows.single.notes, 'Bien toléré');
  });

  testWidgets('a failed deletion keeps the sheet open with a readable message', (tester) async {
    vaccinations.failure = Exception('PGRST301');
    await pumpTab(tester, const VaccinationsTab(petId: 'p1'));

    await tapAndSettle(tester, find.byIcon(Icons.edit_outlined));
    await tapAndSettle(tester, find.text('Supprimer ce vaccin'));

    expect(vaccinations.rows, hasLength(1));
    expect(find.text('Une erreur est survenue, réessaie.'), findsOneWidget);
    expect(find.text('Enregistrer'), findsOneWidget);
  });

  testWidgets('a failed save keeps the sheet open with a readable message', (tester) async {
    vetVisits.failure = Exception('PGRST301');
    await pumpTab(tester, const VetVisitsTab(petId: 'p1'));

    await tapAndSettle(tester, find.byIcon(Icons.edit_outlined));
    await tapAndSettle(tester, find.text('Enregistrer'));

    expect(find.text('Une erreur est survenue, réessaie.'), findsOneWidget);
    expect(find.textContaining('PGRST301'), findsNothing);
  });

  testWidgets('saving a vaccination reloads the reminders', (tester) async {
    await pumpTab(tester, const VaccinationsTab(petId: 'p1'));

    await tapAndSettle(tester, find.byType(FloatingActionButton));
    expect(find.textContaining('Supprimer'), findsNothing);
    await tester.enterText(find.byType(TextField).first, 'CHPPiL');
    await tapAndSettle(tester, find.text('Enregistrer'));

    expect(vaccinations.rows, hasLength(2));
    expect(reminderFetches, 2);
  });

  testWidgets('a vaccination reminder can be removed', (tester) async {
    await pumpTab(tester, const VaccinationsTab(petId: 'p1'));

    await tapAndSettle(tester, find.byIcon(Icons.edit_outlined));
    await tapAndSettle(tester, find.text('Aucun'));
    expect(find.text('Pas de rappel'), findsOneWidget);
    await tapAndSettle(tester, find.text('Enregistrer'));

    expect(vaccinations.rows.single.nextDueDate, isNull);
  });

  testWidgets('a treatment reminder can be removed', (tester) async {
    await pumpTab(tester, const TreatmentsTab(petId: 'p1'));

    await tapAndSettle(tester, find.byIcon(Icons.edit_outlined));
    await tapAndSettle(tester, find.text('Aucun'));
    await tapAndSettle(tester, find.text('Enregistrer'));

    expect(treatments.rows.single.nextDueDate, isNull);
  });

  testWidgets('a form left incomplete says what is missing and saves nothing', (tester) async {
    await pumpTab(tester, const VaccinationsTab(petId: 'p1'));
    await tapAndSettle(tester, find.byType(FloatingActionButton));
    await tapAndSettle(tester, find.text('Enregistrer'));

    expect(find.text('Indique le nom du vaccin.'), findsOneWidget);
    expect(vaccinations.rows, hasLength(1));
  });

  testWidgets('a weight has to be a positive number', (tester) async {
    await pumpTab(tester, const WeightTab(petId: 'p1'));
    await tapAndSettle(tester, find.byType(FloatingActionButton));

    for (final typed in ['', 'lourd', '0', '-3']) {
      await tester.enterText(find.byType(TextField), typed);
      await tapAndSettle(tester, find.text('Enregistrer'));
      expect(find.text('Indique un poids, par exemple 4,2.'), findsOneWidget, reason: typed);
    }
    expect(weights.rows, hasLength(1));

    await tester.enterText(find.byType(TextField), '4,2');
    await tapAndSettle(tester, find.text('Enregistrer'));
    expect(weights.rows.last.weightKg, 4.2);
  });

  testWidgets('notes can be read, changed and cleared', (tester) async {
    await pumpTab(tester, const VaccinationsTab(petId: 'p1'));
    expect(find.textContaining('Bien toléré'), findsOneWidget);

    await tapAndSettle(tester, find.byIcon(Icons.edit_outlined));
    await tester.enterText(find.widgetWithText(TextField, 'Bien toléré'), 'Lot A12');
    await tapAndSettle(tester, find.text('Enregistrer'));
    expect(vaccinations.rows.single.notes, 'Lot A12');

    await tapAndSettle(tester, find.byIcon(Icons.edit_outlined));
    await tester.enterText(find.widgetWithText(TextField, 'Lot A12'), ' ');
    await tapAndSettle(tester, find.text('Enregistrer'));
    expect(vaccinations.rows.single.notes, isNull);
  });
}
