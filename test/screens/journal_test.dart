import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:pawfolio/documents.dart';
import 'package:pawfolio/export/pet_exporter.dart';
import 'package:pawfolio/models/journal_entry.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/models/pet_document.dart';
import 'package:pawfolio/providers/documents_provider.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/providers/reminders_provider.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/screens/pet_detail/pet_detail_screen.dart';
import 'package:pawfolio/screens/pet_detail/widgets/more_records_card.dart';
import 'package:pawfolio/screens/records/journal_screen.dart';

import '../due_item.dart';
import '../fake_records.dart';

const _rex = Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: 'dog');

JournalEntry _entry(
  String id,
  Symptom symptom, {
  int daysAgo = 0,
  TimeOfDay? time,
  String? notes,
}) => JournalEntry(
  id: id,
  petId: 'p1',
  date: inDays(-daysAgo),
  time: time,
  symptom: symptom,
  notes: notes,
);

/// The way to it from the pet's page.
final _card = find.descendant(
  of: find.byType(MoreRecordsCard),
  matching: find.text('Journal'),
);

void main() {
  late FakeRecords records;
  late List<(String, String)> exported;
  Object? exportFailure;

  setUp(() {
    records = FakeRecords();
    exported = [];
    exportFailure = null;
  });

  Future<void> open(
    WidgetTester tester, {
    Pet pet = _rex,
    String at = '/pets/p1/journal',
  }) async {
    tester.view
      ..physicalSize = const Size(400, 1800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          ...records.overrides,
          petsProvider.overrideWith((ref) async => [pet]),
          upcomingRemindersProvider.overrideWith((ref) async => <DueItem>[]),
          documentPickerProvider.overrideWithValue(
            (_) async => [
              PickedDocument.check(
                'patte.jpg',
                Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, ...utf8.encode('photo')]),
              ),
            ],
          ),
          petExporterProvider.overrideWithValue((pet, format) async {
            if (exportFailure case final failure?) throw failure;
            exported.add((pet.name, format));
          }),
        ],
        child: MaterialApp.router(
          routerConfig: GoRouter(
            initialLocation: at,
            routes: [
              GoRoute(
                path: '/pets/:id',
                builder: (_, _) => const PetDetailScreen(petId: 'p1'),
                routes: [
                  GoRoute(
                    path: 'journal',
                    builder: (_, _) => const JournalScreen(petId: 'p1'),
                  ),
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

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('a symptom is noted, with a photo, as it happens', (tester) async {
    await open(tester);
    expect(find.text('Rien de noté'), findsOneWidget);

    await tap(tester, find.text('Ajouter'));
    await tap(tester, find.text('Enregistrer'));
    expect(find.text('Choisis ce que tu as remarqué.'), findsOneWidget);

    await tap(tester, find.text('Boiterie'));
    await tester.enterText(find.byType(TextField), 'Patte avant gauche');
    await tap(tester, find.text('Joindre une photo ou un PDF'));
    await tap(tester, find.text('Choisir des photos'));
    await tap(tester, find.text('Enregistrer'));

    final entry = records.journal.rows.single;
    expect(entry.symptom, Symptom.limping);
    expect(entry.date.day, DateTime.now().day);
    expect(entry.time, isNotNull);
    expect(entry.notes, 'Patte avant gauche');
    expect(records.documents.rows.single.record, (source: DocumentSource.journal, id: entry.id));

    expect(find.text('Boiterie'), findsOneWidget);
    expect(find.textContaining('Patte avant gauche'), findsOneWidget);
    expect(find.bySemanticsLabel('Ouvrir patte.jpg'), findsOneWidget);
  });

  testWidgets('anything else has to be described', (tester) async {
    await open(tester);
    await tap(tester, find.text('Ajouter'));
    await tap(tester, find.text('Autre chose'));
    await tap(tester, find.text('Enregistrer'));
    expect(find.text('Décris ce que tu as remarqué.'), findsOneWidget);
    expect(records.journal.rows, isEmpty);
  });

  testWidgets('noted for another day, the time it is now is left out', (tester) async {
    await open(tester);
    await tap(tester, find.text('Ajouter'));
    await tap(tester, find.text('Toux'));
    await tap(tester, find.byIcon(Icons.calendar_today_outlined));
    // The month before, whatever the day the test runs.
    await tap(tester, find.byIcon(Icons.chevron_left));
    await tap(tester, find.text('10'));
    await tap(tester, find.text('OK'));
    await tap(tester, find.text('Enregistrer'));

    expect(records.journal.rows.single.date.day, 10);
    expect(records.journal.rows.single.time, isNull);
  });

  testWidgets('an entry is changed, then deleted, and can come back', (tester) async {
    records = FakeRecords(
      journal: [_entry('j1', Symptom.cough, time: const TimeOfDay(hour: 7, minute: 40))],
    );
    await open(tester);
    await tap(tester, find.text('Toux'));
    await tester.enterText(find.byType(TextField), 'Surtout la nuit');
    await tap(tester, find.text('Enregistrer'));
    expect(records.journal.rows.single.notes, 'Surtout la nuit');
    expect(records.journal.rows.single.time, const TimeOfDay(hour: 7, minute: 40));

    await tap(tester, find.text('Toux'));
    await tap(tester, find.text('Supprimer du journal'));
    expect(records.journal.rows, isEmpty);
    await tap(tester, find.text('Annuler'));
    expect(records.journal.rows.single.notes, 'Surtout la nuit');
  });

  testWidgets('it sums up the last days for the vet, and is sent to them', (tester) async {
    records = FakeRecords(
      journal: [
        _entry('j1', Symptom.vomiting),
        _entry('j2', Symptom.vomiting, daysAgo: 3),
        _entry('j3', Symptom.limping, daysAgo: 60),
      ],
    );
    await open(tester);
    expect(find.text('Vomissement, 2 fois'), findsOneWidget);
    expect(find.text('Boiterie, 1 fois'), findsNothing);

    await tap(tester, find.text('Envoyer au véto'));
    expect(exported, [('Rex', 'pdf')]);

    exportFailure = http.ClientException('down');
    await tap(tester, find.text('Envoyer au véto'));
    expect(find.byType(SnackBar), findsOneWidget);
    // Ready for another try.
    expect(find.text('Envoyer au véto'), findsOneWidget);

    await tap(tester, find.text('Urgence'));
    expect(find.text('La page Urgence'), findsOneWidget);
  });

  testWidgets('the page of the pet leads to it, and tells the last entry', (tester) async {
    await open(tester, at: '/pets/p1');
    expect(find.text('Symptômes et observations, pour ton véto'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    records = FakeRecords(journal: [_entry('j1', Symptom.itching, daysAgo: 1)]);
    await open(tester, at: '/pets/p1');
    expect(find.text('Démangeaisons, hier'), findsOneWidget);
    await tap(tester, _card);
    expect(find.text('Envoyer au véto'), findsOneWidget);
  });

  testWidgets('a pet that died keeps its journal, without an invitation to write', (tester) async {
    final pet = Pet(
      id: 'p1',
      ownerId: 'u1',
      name: 'Rex',
      species: 'dog',
      diedOn: DateTime(2026, 12, 3),
    );
    await open(tester, pet: pet, at: '/pets/p1');
    expect(_card, findsNothing);

    await tester.pumpWidget(const SizedBox());
    records = FakeRecords(journal: [_entry('j1', Symptom.tiredness, daysAgo: 40)]);
    await open(tester, pet: pet, at: '/pets/p1');
    expect(_card, findsOneWidget);
  });

  testWidgets('the rest of the page opens without the journal, unless it was refused', (
    tester,
  ) async {
    records.journal.loadFailure = http.ClientException('down');
    await open(tester, at: '/pets/p1');
    expect(_card, findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    records.journal.loadFailure = StateError('refused');
    await open(tester, at: '/pets/p1');
    expect(_card, findsNothing);
    expect(find.text('Réessayer'), findsOneWidget);
  });
}
