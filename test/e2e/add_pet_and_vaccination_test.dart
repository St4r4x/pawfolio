import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pawfolio/body_shape.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/providers/reminders_provider.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/repositories/pets_repository.dart';
import 'package:pawfolio/screens/home/home_screen.dart';
import 'package:pawfolio/screens/pet_detail/pet_detail_screen.dart';
import 'package:pawfolio/weights.dart';
import 'package:pawfolio/widgets/record_tile.dart';

import '../fake_records.dart';

class FakePetsRepository implements PetsRepository {
  final List<Pet> pets = [];

  @override
  Future<List<Pet>> fetchAll() async => [...pets];

  @override
  Future<Pet> create(Pet pet) async {
    final created = Pet(id: 'p1', ownerId: 'u1', name: pet.name, species: pet.species);
    pets.add(created);
    return created;
  }

  @override
  Future<Pet> update(Pet pet) async {
    final index = pets.indexWhere((p) => p.id == pet.id);
    if (index != -1) pets[index] = pet;
    return pet;
  }

  @override
  Future<void> setTargetWeight(String petId, WeightRange? range) async {}

  @override
  Future<void> setWeighing(String petId, WeighingPlan? plan) async {}

  @override
  Future<void> setBodyCheck(String petId, BodyCheck? check) async {}

  @override
  Future<void> postponeWeighing(String petId, DateTime until) async {}

  @override
  Future<void> setDiedOn(String petId, DateTime? date) async {}

  @override
  Future<void> setCare(String petId, PetCare care) async {}

  @override
  Future<void> delete(Pet pet) async => pets.removeWhere((p) => p.id == pet.id);
}

void main() {
  testWidgets('add a pet, then add a vaccination, and see it on its page', (tester) async {
    // Tall enough for the whole page.
    tester.view
      ..physicalSize = const Size(400, 1600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const HomeScreen()),
        GoRoute(
          path: '/pets/:id',
          builder: (_, state) => PetDetailScreen(petId: state.pathParameters['id']!),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          petsRepositoryProvider.overrideWithValue(FakePetsRepository()),
          upcomingRemindersProvider.overrideWith((ref) async => <DueItem>[]),
          ...FakeRecords().overrides,
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Ajouter un animal'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Rex');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Rex'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ajouter'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Un vaccin'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Rage');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();

    // On its tile, then in the history.
    expect(find.text('Rage'), findsNWidgets(2));
    await tester.scrollUntilVisible(
      find.widgetWithText(RecordTile, 'Rage'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
  });
}
