import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/models/treatment.dart';
import 'package:pawfolio/models/vaccination.dart';
import 'package:pawfolio/models/weight_entry.dart';
import 'package:pawfolio/providers/clock_provider.dart';
import 'package:pawfolio/providers/current_user_id_provider.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/providers/reminders_provider.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/repositories/pets_repository.dart';
import 'package:pawfolio/repositories/reminders_repository.dart';
import 'package:pawfolio/screens/home/home_screen.dart';
import 'package:pawfolio/screens/pet_detail/pet_detail_screen.dart';
import 'package:pawfolio/screens/records/treatments_screen.dart';
import 'package:pawfolio/screens/records/vaccinations_screen.dart';
import 'package:pawfolio/screens/records/weight_screen.dart';
import 'package:pawfolio/screens/reminders/reminders_screen.dart';

import '../due_item.dart';
import '../fake_records.dart';

class _FakePets extends Fake implements PetsRepository {
  _FakePets(this.pets);

  final List<Pet> pets;

  @override
  Future<List<Pet>> fetchAll() async => [...pets];

  @override
  Future<void> setDiedOn(String petId, DateTime? date) async {
    final index = pets.indexWhere((pet) => pet.id == petId);
    pets[index] = _pet(petId, pets[index].name, diedOn: date);
  }
}

/// Answers for every pet, even one whose reminders the server would leave out: a phone
/// may still have an old copy.
class _FakeReminders extends Fake implements RemindersRepository {
  @override
  Future<List<DueItem>> fetchUpcoming(Map<String, String> petNamesById, {DateTime? now}) async => [
    for (final MapEntry(key: id, value: name) in petNamesById.entries)
      dueItem('Rage', inDays(-2), petId: id, petName: name),
  ];
}

Pet _pet(String id, String name, {DateTime? diedOn}) => Pet(
  id: id,
  ownerId: 'u1',
  name: name,
  species: 'dog',
  sex: 'male',
  birthDate: DateTime(2014, 12, 25),
  diedOn: diedOn,
);

void main() {
  late _FakePets pets;
  late FakeRecords records;

  setUp(() {
    records = FakeRecords(
      vaccinations: [
        Vaccination(
          id: 'v1',
          petId: 'p1',
          name: 'Rage',
          dateAdministered: inDays(-367),
          nextDueDate: inDays(-2),
        ),
      ],
      treatments: [
        Treatment(
          id: 't1',
          petId: 'p1',
          type: 'other',
          name: 'Amoxicilline',
          dateGiven: inDays(-1),
          doseTimes: const [TimeOfDay(hour: 8, minute: 0)],
        ),
      ],
      weights: [WeightEntry(id: 'w1', petId: 'p1', weightKg: 30, recordedAt: inDays(-3))],
    );
  });

  Future<void> open(WidgetTester tester, List<Pet> all, {String at = '/'}) async {
    pets = _FakePets([...all]);
    tester.view
      ..physicalSize = const Size(400, 1800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          petsRepositoryProvider.overrideWithValue(pets),
          remindersRepositoryProvider.overrideWithValue(_FakeReminders()),
          currentUserIdProvider.overrideWith((ref) => Stream.value('u1')),
          // The birthday of them all.
          clockProvider.overrideWithValue(() => DateTime(2026, 12, 25, 9)),
          ...records.overrides,
        ],
        child: MaterialApp.router(
          routerConfig: GoRouter(
            initialLocation: at,
            routes: [
              GoRoute(path: '/', builder: (_, _) => const HomeScreen()),
              GoRoute(path: '/rappels', builder: (_, _) => const RemindersScreen()),
              GoRoute(
                path: '/pets/:id',
                builder: (_, state) => PetDetailScreen(petId: state.pathParameters['id']!),
              ),
              GoRoute(path: '/vaccins', builder: (_, _) => const VaccinationsScreen(petId: 'p1')),
              GoRoute(path: '/traitements', builder: (_, _) => const TreatmentsScreen(petId: 'p1')),
              GoRoute(path: '/poids', builder: (_, _) => const WeightScreen(petId: 'p1')),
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

  final rex = _pet('p1', 'Rex', diedOn: DateTime(2026, 12, 3));
  final mia = _pet('p2', 'Mia');

  testWidgets('a pet is kept in memory from its form, and brought back', (tester) async {
    await open(tester, [_pet('p1', 'Rex'), mia]);
    await tap(tester, find.text('Rex'));
    await tap(tester, find.byTooltip('Autres actions'));
    await tap(tester, find.text('Modifier Rex'));
    await tap(tester, find.byTooltip("Plus d'actions"));
    await tap(tester, find.text('Garder en souvenir'));
    expect(find.text('En souvenir de Rex'), findsOneWidget);
    await tap(tester, find.text('Enregistrer').last);

    // Both sheets are closed.
    expect(find.text('Enregistrer'), findsNothing);
    expect(pets.pets.first.diedOn, isNotNull);
    expect(find.textContaining('Décédé le'), findsOneWidget);
    expect(find.text('Faire garder'), findsNothing);

    await tap(tester, find.text('En souvenir'));
    await tap(tester, find.byTooltip("Plus d'actions"));
    await tap(tester, find.text('Reprendre ses rappels'));
    expect(pets.pets.first.diedOn, isNull);
    expect(find.text('Rex est de retour parmi tes animaux'), findsOneWidget);
    expect(find.text('Faire garder'), findsOneWidget);
  });

  testWidgets('leaving the memory sheet leaves the form open', (tester) async {
    await open(tester, [_pet('p1', 'Rex')], at: '/pets/p1');
    await tap(tester, find.byTooltip('Autres actions'));
    await tap(tester, find.text('Modifier Rex'));
    await tap(tester, find.byTooltip("Plus d'actions"));
    await tap(tester, find.text('Garder en souvenir'));
    await tap(tester, find.byTooltip('Fermer').last);
    expect(find.text('Modifier Rex'), findsOneWidget);
    expect(pets.pets.single.diedOn, isNull);
  });

  testWidgets('home keeps it apart, without a reminder nor a birthday', (tester) async {
    await open(tester, [rex, mia]);

    expect(find.textContaining('Joyeux anniversaire'), findsOneWidget);
    expect(find.textContaining('Rex ·'), findsNothing);
    expect(find.text('2014 – 2026'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('En souvenir')).dy,
      greaterThan(tester.getTopLeft(find.textContaining('Conseil du jour')).dy),
    );
    await tap(tester, find.text('Rex'));
    expect(find.text('Décédé le 3 décembre 2026'), findsOneWidget);
  });

  testWidgets('without any other pet, home is quiet, and one can still be added', (tester) async {
    await open(tester, [rex]);

    expect(find.text('En souvenir'), findsOneWidget);
    expect(find.textContaining('Conseil du jour'), findsNothing);
    expect(find.text('À faire'), findsNothing);
    await tap(tester, find.text('Ajouter un animal'));
    expect(find.text('Enregistrer'), findsOneWidget);
  });

  testWidgets('its reminders are gone, and none can be added', (tester) async {
    await open(tester, [rex, mia], at: '/rappels');
    expect(find.text('Mia · 2 jours de retard'), findsOneWidget);
    expect(find.textContaining('Rex'), findsNothing);
  });

  testWidgets('its records say nothing of what comes next', (tester) async {
    await open(tester, [rex], at: '/vaccins');
    expect(find.text('Rage'), findsOneWidget);
    expect(find.textContaining('rappel le'), findsNothing);
    expect(find.text('Fait'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await open(tester, [rex], at: '/traitements');
    expect(find.text('Amoxicilline'), findsOneWidget);
    expect(find.text('En cours'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await open(tester, [rex], at: '/poids');
    expect(find.text('30 kg'), findsWidgets);
    expect(find.text('Poids cible'), findsNothing);
    expect(find.text('Rappel de pesée'), findsNothing);
  });

  testWidgets('it did not die before it was born', (tester) async {
    await open(tester, [_pet('p1', 'Rex', diedOn: DateTime(2014, 12, 24))], at: '/pets/p1');
    await tap(tester, find.text('En souvenir'));
    await tap(tester, find.text('Enregistrer'));
    expect(find.text('Cette date est avant sa naissance.'), findsOneWidget);
  });
}
