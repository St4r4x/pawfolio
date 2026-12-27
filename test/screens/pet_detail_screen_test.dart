import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/body_shape.dart';
import 'package:pawfolio/models/pet_document.dart';
import 'package:pawfolio/screens/album/album_thumbnail.dart';
import 'package:pawfolio/export/pet_exporter.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/models/treatment.dart';
import 'package:pawfolio/models/vaccination.dart';
import 'package:pawfolio/models/vet_visit.dart';
import 'package:pawfolio/models/weight_entry.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/providers/reminders_provider.dart';
import 'package:pawfolio/providers/vaccinations_provider.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/screens/pet_detail/pet_detail_screen.dart';
import 'package:pawfolio/screens/pet_detail/widgets/pet_history.dart';
import 'package:pawfolio/widgets/pet_avatar.dart';
import 'package:pawfolio/widgets/record_tile.dart';

import '../due_item.dart';
import '../fake_records.dart';

void main() {
  testWidgets("shows the pet's portrait, name and breed", (tester) async {
    final pets = [
      const Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: 'dog', breed: 'Labrador'),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          petsProvider.overrideWith((ref) async => pets),
          upcomingRemindersProvider.overrideWith((ref) async => []),
          ...FakeRecords().overrides,
        ],
        child: const MaterialApp(home: PetDetailScreen(petId: 'p1')),
      ),
    );
    await tester.pumpAndSettle();

    // The second one is the title bar's, there once the portrait has scrolled away.
    expect(find.text('Rex'), findsNWidgets(2));
    expect(find.text('Labrador'), findsOneWidget);
    expect(find.byType(PetPortrait), findsOneWidget);
  });

  testWidgets('the menu offers PDF, CSV, and JSON', (tester) async {
    final pets = [const Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: 'dog')];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          petsProvider.overrideWith((ref) async => pets),
          upcomingRemindersProvider.overrideWith((ref) async => []),
          ...FakeRecords().overrides,
        ],
        child: const MaterialApp(home: PetDetailScreen(petId: 'p1')),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Autres actions'));
    await tester.pumpAndSettle();

    expect(find.text('Exporter en PDF'), findsOneWidget);
    expect(find.text('Exporter en CSV'), findsNothing);
    await tester.tap(find.text('Autres formats'));
    await tester.pumpAndSettle();
    expect(find.text('Exporter en CSV'), findsOneWidget);
    expect(find.text('Exporter en JSON'), findsOneWidget);
  });

  testWidgets('tapping an export option calls the exporter with the matching format', (tester) async {
    final pets = [const Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: 'dog')];
    String? requestedFormat;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          petsProvider.overrideWith((ref) async => pets),
          upcomingRemindersProvider.overrideWith((ref) async => []),
          ...FakeRecords().overrides,
          petExporterProvider.overrideWithValue((pet, format) async => requestedFormat = format),
        ],
        child: const MaterialApp(home: PetDetailScreen(petId: 'p1')),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Autres actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Autres formats'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Exporter en CSV'));
    await tester.pumpAndSettle();

    expect(requestedFormat, 'csv');
  });

  testWidgets('shows a predispositions info icon for a breed with curated entries', (tester) async {
    final pets = [
      const Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: 'dog', breed: 'Labrador'),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          petsProvider.overrideWith((ref) async => pets),
          upcomingRemindersProvider.overrideWith((ref) async => []),
          ...FakeRecords().overrides,
        ],
        child: const MaterialApp(home: PetDetailScreen(petId: 'p1')),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byIcon(Icons.info_outline),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.info_outline));
    await tester.pumpAndSettle();

    expect(find.text('Dysplasie de la hanche'), findsOneWidget);
    expect(find.textContaining('ne remplacent pas l\'avis d\'un vétérinaire'), findsOneWidget);
  });

  testWidgets('hides the predispositions info icon for a breed with no curated entry', (tester) async {
    final pets = [
      const Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: 'dog', breed: 'Bâtard'),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          petsProvider.overrideWith((ref) async => pets),
          upcomingRemindersProvider.overrideWith((ref) async => []),
          ...FakeRecords().overrides,
        ],
        child: const MaterialApp(home: PetDetailScreen(petId: 'p1')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.info_outline), findsNothing);
  });

  testWidgets('hides the predispositions info icon when the pet has no breed', (tester) async {
    final pets = [const Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: 'dog')];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          petsProvider.overrideWith((ref) async => pets),
          upcomingRemindersProvider.overrideWith((ref) async => []),
          ...FakeRecords().overrides,
        ],
        child: const MaterialApp(home: PetDetailScreen(petId: 'p1')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.info_outline), findsNothing);
  });

  group('health', () {
    Future<void> pumpPage(
      WidgetTester tester, {
      required FakeRecords records,
      List<DueItem> reminders = const [],
      Pet pet = const Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: 'dog'),
      Widget page = const PetDetailScreen(petId: 'p1'),
    }) async {
      tester.view
        ..physicalSize = const Size(400, 2400)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            petsProvider.overrideWith((ref) async => [pet]),
            upcomingRemindersProvider.overrideWith((ref) async => reminders),
            ...records.overrides,
          ],
          child: MaterialApp(home: page),
        ),
      );
      await tester.pumpAndSettle();
    }

    const history = HistoryScreen(petId: 'p1');

    testWidgets('each tile shows what is most pressing, or else what was last done', (
      tester,
    ) async {
      await pumpPage(
        tester,
        records: FakeRecords(
          treatments: [
            Treatment(
              id: 't1',
              petId: 'p1',
              type: 'dewormer',
              name: 'Milbemax',
              dateGiven: DateTime(2024, 9, 24),
            ),
          ],
          weights: [
            WeightEntry(id: 'w2', petId: 'p1', weightKg: 32.4, recordedAt: DateTime(2024, 12, 2)),
            WeightEntry(id: 'w1', petId: 'p1', weightKg: 32.1, recordedAt: DateTime(2024, 9, 3)),
          ],
        ),
        reminders: [
          dueItem('Rage', inDays(-35)),
          dueItem('Typhus', inDays(4)),
          dueItem('Contrôle', DateTime(2099, 1, 12), source: ReminderSource.vetVisit),
          dueItem("Un autre animal", inDays(-1), petId: 'p2'),
        ],
      );

      expect(find.text('Rage'), findsOneWidget);
      expect(find.text('35 j de retard'), findsOneWidget);
      expect(find.text('Typhus'), findsNothing);
      expect(find.text('Un autre animal'), findsNothing);
      expect(find.text('Donné le 24 sept. 2024'), findsOneWidget);
      expect(find.text('Prévu le 12 janv.'), findsOneWidget);
      expect(find.text('+0,3 kg en 3 mois'), findsOneWidget);
    });

    testWidgets('the weight is compared with the target, when there is one', (tester) async {
      await pumpPage(
        tester,
        pet: const Pet(
          id: 'p1',
          ownerId: 'u1',
          name: 'Rex',
          species: 'dog',
          targetWeight: (min: 30, max: 32),
        ),
        records: FakeRecords(
          weights: [
            WeightEntry(id: 'w1', petId: 'p1', weightKg: 32.4, recordedAt: DateTime(2024)),
          ],
        ),
      );

      expect(find.text('0,4 kg au-dessus'), findsOneWidget);
    });

    testWidgets('a shape to do something about shows without a target', (tester) async {
      Future<void> pump(BodyShape shape) => pumpPage(
        tester,
        pet: Pet(
          id: 'p1',
          ownerId: 'u1',
          name: 'Rex',
          species: 'dog',
          bodyCheck: (shape: shape, on: DateTime(2026, 12, 3)),
        ),
        records: FakeRecords(),
      );
      await pump(BodyShape.round);
      expect(find.text('Trop rond'), findsOneWidget);
      await pump(BodyShape.ideal);
      expect(find.text('Bien'), findsNothing);
    });

    testWidgets('the last photos of its album lead to the others', (tester) async {
      await pumpPage(
        tester,
        records: FakeRecords(
          documents: [
            for (var day = 1; day <= 6; day++)
              PetDocument(
                id: 'a$day',
                petId: 'p1',
                name: 'Photo $day',
                path: 'u1/p1/$day.jpg',
                mimeType: 'image/jpeg',
                createdAt: DateTime(2026, 12, day),
                takenOn: DateTime(2026, 12, day),
              ),
          ],
        ),
      );
      await tester.ensureVisible(find.text('Pratique'));
      final shown = tester.widgetList<AlbumThumbnail>(find.byType(AlbumThumbnail));
      expect([for (final thumbnail in shown) thumbnail.photo.id], ['a6', 'a5', 'a4', 'a3']);
      // They are no papers.
      expect(find.textContaining('fichier'), findsNothing);
    });

    testWidgets('an empty identity invites to complete it', (tester) async {
      await pumpPage(tester, records: FakeRecords());

      await tester.tap(find.text("Compléter l'identité"));
      await tester.pumpAndSettle();

      expect(find.text('Modifier Rex'), findsOneWidget);
    });

    testWidgets('the identity shows what is known, and copies the microchip', (tester) async {
      Object? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') copied = call.arguments;
          return null;
        },
      );
      await pumpPage(
        tester,
        pet: const Pet(
          id: 'p1',
          ownerId: 'u1',
          name: 'Rex',
          species: 'dog',
          sex: 'male',
          neutered: true,
          microchip: '250269812345678',
          tattoo: '2ABC123',
          allergies: 'Poulet',
          conditions: 'Diabète',
        ),
        records: FakeRecords(),
      );

      expect(find.text('Mâle, stérilisé'), findsOneWidget);
      expect(find.text('Poulet'), findsOneWidget);
      expect(find.text('Diabète'), findsOneWidget);
      expect(find.text("Compléter l'identité"), findsNothing);

      await tester.tap(find.byTooltip('Copier le numéro de puce'));
      await tester.pumpAndSettle();
      expect(copied, {'text': '250269812345678'});
      expect(find.text('Numéro de puce copié'), findsOneWidget);
      expect(find.text('2ABC123'), findsOneWidget);
      await tester.tap(find.byTooltip('Copier le numéro de tatouage'));
      await tester.pumpAndSettle();
      expect(copied, {'text': '2ABC123'});
    });

    testWidgets('the page shows the last things done, and leads to all of them', (tester) async {
      await pumpPage(
        tester,
        records: FakeRecords(
          vetVisits: [
            for (var day = 1; day <= 4; day++)
              VetVisit(
                id: 'r$day',
                petId: 'p1',
                visitDate: DateTime(day == 2 ? 2023 : 2024, 9, day),
                reason: 'Visite $day',
              ),
          ],
        ),
      );
      expect(find.text('Visite 4'), findsOneWidget);
      expect(find.text('Visite 3'), findsOneWidget);
      expect(find.text('Visite 2'), findsNothing);
      expect(find.text('Tout voir'), findsOneWidget);
      expect(find.byType(ChoiceChip), findsNothing);
    });

    testWidgets('the history goes from the latest record to the oldest, year by year', (
      tester,
    ) async {
      await pumpPage(
        tester,
        page: history,
        records: FakeRecords(
          vaccinations: [
            Vaccination(
              id: 'v1',
              petId: 'p1',
              name: 'Rage',
              dateAdministered: DateTime(2023, 11, 19),
              notes: 'Lot A12',
            ),
          ],
          vetVisits: [
            VetVisit(id: 'r1', petId: 'p1', visitDate: DateTime(2099), reason: 'À venir'),
            VetVisit(id: 'r2', petId: 'p1', visitDate: DateTime(2024, 9, 3), reason: 'Boiterie'),
          ],
        ),
      );

      double top(String text) => tester.getTopLeft(find.text(text).last).dy;
      expect(top('Historique'), lessThan(top('2024')));
      expect(top('2024'), lessThan(top('Boiterie')));
      expect(top('Boiterie'), lessThan(top('2023')));
      expect(top('2023'), lessThan(top('Rage')));
      expect(find.text('Vaccin · Lot A12'), findsOneWidget);
      // Only what has been done: the visit to come is on the pet's page.
      expect(find.text('2099'), findsNothing);
    });

    testWidgets('the history can be limited to one kind of record', (tester) async {
      final records = FakeRecords(
        vaccinations: [
          Vaccination(id: 'v1', petId: 'p1', name: 'Rage', dateAdministered: DateTime(2023)),
        ],
        weights: [
          WeightEntry(id: 'w1', petId: 'p1', weightKg: 12.5, recordedAt: DateTime(2024)),
        ],
      );
      await pumpPage(tester, page: history, records: records);
      Finder kind(String label) => find.widgetWithText(ChoiceChip, label);
      // Only what there is.
      expect(find.byType(ChoiceChip), findsNWidgets(3));
      expect(kind('Traitements'), findsNothing);

      await tester.tap(kind('Vaccins'));
      await tester.pumpAndSettle();
      expect(find.text('2023'), findsOneWidget);
      expect(find.text('2024'), findsNothing);

      await tester.tap(kind('Tout'));
      await tester.pumpAndSettle();
      expect(find.text('2024'), findsOneWidget);
    });

    testWidgets('the history shows everything again once its kind is gone', (tester) async {
      final records = FakeRecords(
        vaccinations: [
          Vaccination(id: 'v1', petId: 'p1', name: 'Rage', dateAdministered: DateTime(2023)),
        ],
        weights: [
          WeightEntry(id: 'w1', petId: 'p1', weightKg: 12.5, recordedAt: DateTime(2024)),
        ],
      );
      await pumpPage(tester, page: history, records: records);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Vaccins'));
      await tester.pumpAndSettle();

      records.vaccinations.rows.clear();
      ProviderScope.containerOf(
        tester.element(find.byType(HistoryScreen)),
      ).invalidate(vaccinationsProvider('p1'));
      await tester.pumpAndSettle();

      expect(find.byType(ChoiceChip), findsNothing);
      expect(find.text('2024'), findsOneWidget);
    });

    testWidgets('the history says when something was last given', (tester) async {
      await pumpPage(
        tester,
        page: history,
        records: FakeRecords(
          treatments: [
            for (final (index, (name, date)) in [
              ('Milbemax', DateTime(2025, 3, 12)),
              ('Milbemax', DateTime(2024, 9, 1)),
              ('Collier', DateTime(2025, 3, 20)),
            ].indexed)
              Treatment(id: 't$index', petId: 'p1', type: 'dewormer', name: name, dateGiven: date),
          ],
          vetVisits: [
            VetVisit(
              id: 'r1',
              petId: 'p1',
              visitDate: DateTime(2024, 9, 3),
              reason: 'Boiterie',
              notes: 'Repos, puis Milbemax à refaire',
            ),
          ],
        ),
      );
      await tester.tap(find.byTooltip("Chercher dans l'historique"));
      await tester.pumpAndSettle();
      final lines = find.byType(RecordTile);
      expect(lines, findsNWidgets(4));

      Future<void> search(String text) async {
        await tester.enterText(find.byType(TextField), text);
        await tester.pumpAndSettle();
      }

      await search('milbemax');
      expect(lines, findsNWidgets(3));
      await search('MILBEMAX mars');
      expect(find.text('12 mars'), findsOneWidget);
      expect(lines, findsOneWidget);
      await search('réfaire');
      expect(find.text('Boiterie'), findsOneWidget);
      await search('rage');
      expect(find.text("Rien trouvé dans l'historique de Rex."), findsOneWidget);
      await tester.tap(find.byTooltip('Effacer la recherche'));
      await tester.pumpAndSettle();
      expect(lines, findsNWidgets(4));
    });

    testWidgets('a line of the history opens it for editing', (tester) async {
      final records = FakeRecords(
        weights: [
          WeightEntry(id: 'w1', petId: 'p1', weightKg: 12.5, recordedAt: DateTime(2024)),
        ],
      );
      await pumpPage(tester, records: records);

      await tester.tap(find.text('12,5 kg').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '12,7');
      final answer = Completer<void>();
      records.weights.delay = answer.future;
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();
      // The page keeps what it shows, and its position, until the answer comes.
      expect(find.text('12,5 kg'), findsNWidgets(2));
      answer.complete();
      await tester.pumpAndSettle();

      expect(records.weights.rows.single.weightKg, 12.7);
      expect(find.text('12,7 kg'), findsNWidgets(2));
    });
  });

  testWidgets('says so when the pet does not exist any more', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [petsProvider.overrideWith((ref) async => [])],
        child: const MaterialApp(home: PetDetailScreen(petId: 'p1')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text("Cet animal n'existe plus"), findsOneWidget);
  });
}
