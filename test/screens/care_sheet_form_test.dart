import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' show ClientException;
import 'package:pawfolio/body_shape.dart';
import 'package:pawfolio/care_sheet.dart';
import 'package:pawfolio/models/favorite_vet.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/models/ration.dart';
import 'package:pawfolio/models/weight_entry.dart';
import 'package:pawfolio/providers/care_sheet_sender_provider.dart';
import 'package:pawfolio/providers/clock_provider.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/providers/rations_provider.dart';
import 'package:pawfolio/providers/reminders_provider.dart';
import 'package:pawfolio/providers/weight_entries_provider.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/repositories/pets_repository.dart';
import 'package:pawfolio/screens/pet_detail/care_sheet_form.dart';
import 'package:pawfolio/vets/vet_clinic.dart';
import 'package:pawfolio/weights.dart';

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

  Future<void> open(WidgetTester tester, Pet pet) async {
    tester.view
      ..physicalSize = const Size(780, 2400)
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    pets = _FakePets();
    sent = [];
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
          ...FakeRecords(
            favoriteVets: [vet('Lilas'), vet('Parc')],
            weights: [
              WeightEntry(id: 'w1', petId: 'rex', weightKg: 32, recordedAt: DateTime(2026, 12, 20)),
              WeightEntry(id: 'w2', petId: 'mia', weightKg: 4, recordedAt: DateTime(2026, 12, 20)),
            ],
            rations: [
              for (final petId in ['rex', 'mia'])
                Ration(petId: petId, food: PetFood.dry, meals: 2, dryKcal: 380),
            ],
          ).overrides,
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
                    builder: (_) => CareSheetForm(pet: pet),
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
  }

  Finder field(int index) => find.byType(TextField).at(index);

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
    await open(tester, rex);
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
    await open(tester, mia);
    pets.failure = ClientException('offline');

    await tester.tap(find.text('Envoyer la fiche'));
    await tester.pumpAndSettle();

    expect(sent.single.pet.name, 'Mia');
    expect(sent.single.vet?.name, 'Clinique Lilas');
  });

  testWidgets('nothing is sent when it could not be saved', (tester) async {
    await open(tester, mia);
    pets.failure = ClientException('offline');

    await tester.enterText(field(1), 'Griffe le canapé');
    await tester.tap(find.text('Envoyer la fiche'));
    await tester.pumpAndSettle();

    expect(sent, isEmpty);
    expect(find.textContaining('Impossible de contacter le serveur'), findsOneWidget);
    expect(find.text('Griffe le canapé'), findsOneWidget);
  });
}
