import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' show ClientException;
import 'package:pawfolio/body_shape.dart';
import 'package:pawfolio/care_sheet.dart';
import 'package:pawfolio/models/favorite_vet.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/models/ration.dart';
import 'package:pawfolio/models/sitting.dart';
import 'package:pawfolio/models/weight_entry.dart';
import 'package:pawfolio/providers/care_sheet_sender_provider.dart';
import 'package:pawfolio/providers/clock_provider.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/providers/rations_provider.dart';
import 'package:pawfolio/providers/reminders_provider.dart';
import 'package:pawfolio/providers/text_sharer_provider.dart';
import 'package:pawfolio/providers/weight_entries_provider.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/repositories/pets_repository.dart';
import 'package:pawfolio/screens/pet_detail/care_sheet_form.dart';
import 'package:pawfolio/vets/vet_clinic.dart';
import 'package:pawfolio/weights.dart';
import 'package:pawfolio/widgets/date_field.dart';

import '../due_item.dart';
import '../fake_records.dart';

class _FakePets implements PetsRepository {
  final cares = <(String, PetCare)>[];
  Object? failure;

  @override
  Future<void> setWeighing(String petId, WeighingPlan? plan) async {}

  @override
  Future<void> setBodyCheck(String petId, BodyCheck? check) async {}

  @override
  Future<void> postponeWeighing(String petId, DateTime until) async {}

  @override
  Future<void> setDiedOn(String petId, DateTime? date) async {}

  @override
  Future<void> setCare(String petId, PetCare care) async {
    if (failure case final failure?) throw failure;
    cares.add((petId, care));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  const rex = Pet(id: 'rex', ownerId: 'u1', name: 'Rex', species: 'dog', allergies: 'Poulet');
  const mia = Pet(
    id: 'mia',
    ownerId: 'u1',
    name: 'Mia',
    species: 'cat',
    care: (meals: 'Pâtée le soir', habits: null, contact: '06 00 00 00 00'),
  );
  FavoriteVet vet(String id) => FavoriteVet(
    id: id,
    clinic: VetClinic(id: id, name: 'Clinique $id', latitude: 0, longitude: 0),
  );

  late _FakePets pets;
  late List<CareSheet> sent;
  late List<String> texts;
  Object? sharing;
  late FakeRecords records;

  Future<void> open(
    WidgetTester tester,
    Pet pet, {
    Sitting? sitting,
    bool asPdf = false,
  }) async {
    tester.view
      ..physicalSize = const Size(780, 2400)
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    pets = _FakePets();
    sent = [];
    texts = [];
    sharing = null;
    records = FakeRecords(
      favoriteVets: [vet('Lilas'), vet('Parc')],
      weights: [
        WeightEntry(id: 'w1', petId: 'rex', weightKg: 32, recordedAt: DateTime(2026, 12, 20)),
        WeightEntry(id: 'w2', petId: 'mia', weightKg: 4, recordedAt: DateTime(2026, 12, 20)),
      ],
      rations: [
        for (final petId in ['rex', 'mia'])
          Ration(petId: petId, food: PetFood.dry, meals: 2, dryKcal: 380),
      ],
      sittings: [?sitting],
    );
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          petsRepositoryProvider.overrideWithValue(pets),
          petsProvider.overrideWith((ref) async => [rex, mia]),
          clockProvider.overrideWithValue(() => DateTime(2026, 12, 24)),
          upcomingRemindersProvider.overrideWith(
            (ref) async => [
              dueItem('Milbemax', DateTime(2026, 12, 28), petId: 'rex', source: ReminderSource.treatment),
              dueItem('Frontline', DateTime(2026, 12, 28), petId: 'mia', source: ReminderSource.treatment),
            ],
          ),
          careSheetSenderProvider.overrideWithValue((sheet) async => sent.add(sheet)),
          textSharerProvider.overrideWithValue((text) async {
            if (sharing case final failure?) throw failure;
            texts.add(text);
          }),
          ...records.overrides,
        ],
        child: MaterialApp(
          home: Consumer(
            builder: (context, ref, _) {
              ref.watch(petsProvider);
              // What the pet's page has loaded.
              ref.watch(rationProvider(pet.id));
              ref.watch(weightEntriesProvider(pet.id));
              return Scaffold(
                body: TextButton(
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => CareSheetForm(pet: pet, sitting: sitting),
                  ),
                  child: const Text('ouvrir'),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('ouvrir'));
    await tester.pumpAndSettle();
    if (!asPdf) return;
    await tester.tap(find.text('Une fiche PDF'));
    await tester.pumpAndSettle();
  }

  Finder field(int index) => find.byType(TextField).at(index);

  /// Chooses a [day] of the month on screen, December 2026 to begin with.
  Future<void> pickDay(WidgetTester tester, String label, String day, {int months = 0}) async {
    await tester.tap(
      find.descendant(
        of: find.ancestor(of: find.text(label), matching: find.byType(DateField)),
        matching: find.byType(InkWell),
      ),
    );
    await tester.pumpAndSettle();
    for (var i = 0; i < months; i++) {
      await tester.tap(find.byTooltip('Next month'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text(day).last);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
  }

  testWidgets('starts from its ration when nothing was written about meals', (tester) async {
    await open(tester, rex);
    expect(
      find.text('400\u00a0g de croquettes par jour, en 2 repas de 200\u00a0g'),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox());
    await open(tester, mia);
    expect(find.text('Pâtée le soir'), findsOneWidget);
  });

  testWidgets('keeps what was written, and sends what the app knows', (tester) async {
    await open(tester, rex, asPdf: true);
    // The same person answers for every pet.
    expect(find.text('06 00 00 00 00'), findsOneWidget);

    await tester.enterText(field(0), 'Croquettes');
    await tester.tap(find.text('Clinique Parc'));
    await tester.tap(find.text('Envoyer la fiche'));
    await tester.pumpAndSettle();

    const care = (meals: 'Croquettes', habits: null, contact: '06 00 00 00 00');
    expect(pets.cares, [('rex', care)]);
    final sheet = sent.single;
    expect(sheet.pet.care, care);
    expect(sheet.pet.allergies, 'Poulet');
    expect(sheet.tasks.map((task) => task.label), ['Milbemax']);
    expect(sheet.vet?.name, 'Clinique Parc');
    expect(find.text('Envoyer la fiche'), findsNothing);
  });

  testWidgets('unchanged, it is sent without the server', (tester) async {
    await open(tester, mia, asPdf: true);
    pets.failure = ClientException('offline');

    await tester.tap(find.text('Envoyer la fiche'));
    await tester.pumpAndSettle();

    expect(sent.single.pet.name, 'Mia');
    expect(sent.single.vet?.name, 'Clinique Lilas');
  });

  testWidgets('nothing is sent when it could not be saved', (tester) async {
    await open(tester, mia, asPdf: true);
    pets.failure = ClientException('offline');

    await tester.enterText(field(1), 'Griffe le canapé');
    await tester.tap(find.text('Envoyer la fiche'));
    await tester.pumpAndSettle();

    expect(sent, isEmpty);
    expect(find.textContaining('Impossible de contacter le serveur'), findsOneWidget);
    expect(find.text('Griffe le canapé'), findsOneWidget);
  });

  group('a link', () {
    // Whatever the day of the test, the calendar opens on the date chosen before.
    final stay = Sitting(
      id: 's1',
      secret: 'abc',
      sitter: 'Léa',
      from: DateTime(2026, 12, 26),
      until: DateTime(2027, 1, 2),
      petIds: const ['rex', 'mia'],
      vetId: 'Parc',
    );

    testWidgets('needs a name and both dates', (tester) async {
      await open(tester, rex);
      Future<void> send() async {
        await tester.tap(find.text('Envoyer le lien'));
        await tester.pumpAndSettle();
      }

      await send();
      expect(find.text('Écris qui garde Rex.'), findsOneWidget);
      await tester.enterText(field(0), 'Léa');
      await send();
      expect(find.text('Choisis le jour du départ.'), findsOneWidget);
      expect(records.sittings.rows, isEmpty);
      expect(texts, isEmpty);
    });

    testWidgets('is made, then sent', (tester) async {
      await open(tester, rex);
      await tester.enterText(field(0), ' Léa ');
      await pickDay(tester, 'Départ', '15');
      await pickDay(tester, 'Retour', '20', months: 1);
      await tester.tap(find.widgetWithText(FilterChip, 'Mia'));
      await tester.enterText(field(1), 'Croquettes');
      await tester.tap(find.text('Envoyer le lien'));
      await tester.pumpAndSettle();

      final made = records.sittings.rows.single;
      expect(made.sitter, 'Léa');
      expect(made.petIds, ['rex', 'mia']);
      expect(made.vetId, 'Lilas', reason: 'the main one, unless told otherwise');
      expect((made.from.day, made.until.day), (15, 20));
      expect(pets.cares.single.$2.meals, 'Croquettes');
      expect(texts.single, startsWith("Pour t'occuper de Rex et Mia"));
      expect(texts.single, contains('/#/garde/${made.secret}'));
      expect(find.text('Faire garder'), findsNothing);
    });

    testWidgets('that could not be sent is not made twice', (tester) async {
      await open(tester, rex);
      await tester.enterText(field(0), 'Léa');
      await pickDay(tester, 'Départ', '15');
      await pickDay(tester, 'Retour', '20', months: 1);
      sharing = StateError('nobody to hand it to');
      await tester.tap(find.text('Envoyer le lien'));
      await tester.pumpAndSettle();
      expect(texts, isEmpty);
      expect(find.text('Envoyer le lien'), findsOneWidget);

      sharing = null;
      await tester.tap(find.text('Envoyer le lien'));
      await tester.pumpAndSettle();
      expect(records.sittings.rows, hasLength(1));
      expect(texts, hasLength(1));
    });

    testWidgets('sent already is shown, changed, and sent again', (tester) async {
      await open(tester, rex, sitting: stay);
      expect(find.text('Léa a un lien'), findsOneWidget);
      expect(find.text('Du 26 déc. au 2 janv. 2027. Il cesse de marcher ensuite.'), findsOneWidget);
      expect(tester.widget<FilterChip>(find.widgetWithText(FilterChip, 'Mia')).selected, isTrue);

      await tester.tap(find.text('Renvoyer le lien'));
      await tester.pumpAndSettle();
      expect(texts.single, contains('/#/garde/abc'));

      await tester.tap(find.widgetWithText(FilterChip, 'Mia'));
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();
      expect(records.sittings.rows.single.petIds, ['rex']);
      expect(records.sittings.rows.single.vetId, 'Parc');
      expect(texts, hasLength(1), reason: 'the link is the same');
    });

    testWidgets('is stopped for good, once sure', (tester) async {
      await open(tester, rex, sitting: stay);
      Future<void> stop() async {
        await tester.tap(find.byTooltip("Plus d'actions"));
        await tester.pumpAndSettle();
        await tester.tap(find.text("Arrêter l'accès"));
        await tester.pumpAndSettle();
      }

      await stop();
      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();
      expect(records.sittings.rows, hasLength(1));

      records.sittings.failure = ClientException('offline');
      await stop();
      await tester.tap(find.text('Arrêter'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Impossible de contacter le serveur'), findsOneWidget);

      records.sittings.failure = null;
      await stop();
      await tester.tap(find.text('Arrêter'));
      await tester.pumpAndSettle();
      expect(records.sittings.rows, isEmpty);
      expect(find.text('Le lien de Léa ne marche plus.'), findsOneWidget);
      expect(find.text('Faire garder'), findsNothing);
    });

    testWidgets('says when another pet has no instructions yet', (tester) async {
      await open(tester, mia);
      expect(find.textContaining("Rien n'est encore écrit pour Rex."), findsNothing);
      await tester.tap(find.widgetWithText(FilterChip, 'Rex'));
      await tester.pumpAndSettle();
      expect(find.textContaining("Rien n'est encore écrit pour Rex."), findsOneWidget);
    });
  });
}
