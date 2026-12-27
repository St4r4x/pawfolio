import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/models/vaccination.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/providers/reminders_provider.dart';
import 'package:pawfolio/providers/vaccinations_provider.dart';
import 'package:pawfolio/repositories/vaccinations_repository.dart';
import 'package:pawfolio/screens/records/vaccinations_screen.dart';
import 'package:pawfolio/widgets/record_tile.dart';

import '../fake_records.dart';

class _FakeVaccinationsRepository extends Fake implements VaccinationsRepository {
  _FakeVaccinationsRepository(this.vaccinations);

  final List<Vaccination> vaccinations;
  Vaccination? updated;

  @override
  Future<List<Vaccination>> fetchForPet(String petId) async => vaccinations;

  @override
  Future<void> create(Vaccination vaccination) async {}

  @override
  Future<void> update(Vaccination vaccination) async => updated = vaccination;

  @override
  Future<void> delete(String id) async {}
}

void main() {
  testWidgets('editing a vaccination pre-fills the sheet and calls update', (tester) async {
    final vaccination = Vaccination(
      id: 'v1',
      petId: 'p1',
      name: 'Rage',
      dateAdministered: DateTime(2024, 1, 1),
    );
    final repo = _FakeVaccinationsRepository([vaccination]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [vaccinationsRepositoryProvider.overrideWithValue(repo)],
        child: const MaterialApp(home: VaccinationsScreen(petId: 'p1')),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(RecordTile));
    await tester.pumpAndSettle();

    expect(find.text('Rage'), findsWidgets);

    await tester.enterText(find.byType(TextField).first, 'Rage (rappel)');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();

    expect(repo.updated?.name, 'Rage (rappel)');
  });

  testWidgets('a new vaccination offers the usual names, and takes any other', (tester) async {
    tester.view
      ..physicalSize = const Size(400, 1400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final records = FakeRecords();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          petsProvider.overrideWith(
            (ref) async => [const Pet(id: 'p1', ownerId: 'u1', name: 'Mia', species: 'cat')],
          ),
          upcomingRemindersProvider.overrideWith((ref) async => []),
          ...records.overrides,
        ],
        child: const MaterialApp(home: VaccinationsScreen(petId: 'p1')),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> tap(Finder finder) async {
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await tap(find.text('Ajouter'));
    expect(find.widgetWithText(ChoiceChip, 'CHPPiL'), findsNothing);
    await tap(find.widgetWithText(ChoiceChip, 'Leucose'));
    expect(
      tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Leucose')).selected,
      isTrue,
    );
    await tap(find.text('Enregistrer'));

    await tap(find.text('Ajouter'));
    await tester.enterText(find.byType(TextField).first, 'Leucose et rage');
    await tap(find.text('Enregistrer'));

    expect(records.vaccinations.rows.map((row) => row.name), ['Leucose', 'Leucose et rage']);
    await tap(find.text('Leucose et rage'));
    expect(find.widgetWithText(ChoiceChip, 'Rage'), findsNothing);
  });
}
