import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/models/vet_visit.dart';
import 'package:pawfolio/providers/vet_visits_provider.dart';
import 'package:pawfolio/repositories/vet_visits_repository.dart';
import 'package:pawfolio/screens/records/vet_visits_screen.dart';

void main() {
  testWidgets('editing a vet visit pre-fills the sheet and calls update', (tester) async {
    final visit = VetVisit(
      id: 'vv1',
      petId: 'p1',
      visitDate: DateTime(2024, 4, 10),
      reason: 'Contrôle annuel',
    );
    VetVisit? updated;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          vetVisitsRepositoryProvider.overrideWithValue(
            _FakeVetVisitsRepository([visit], onUpdate: (v) => updated = v),
          ),
        ],
        child: const MaterialApp(home: VetVisitsScreen(petId: 'p1')),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();

    expect(find.text('Contrôle annuel'), findsWidgets);

    await tester.enterText(find.byType(TextField).first, 'Contrôle annuel + vaccin');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();

    expect(updated?.reason, 'Contrôle annuel + vaccin');
  });

  testWidgets('a time can be given, then taken away', (tester) async {
    final visit = VetVisit(id: 'vv1', petId: 'p1', visitDate: DateTime(2099, 1, 12), reason: 'Bilan');
    final updates = <VetVisit>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          vetVisitsRepositoryProvider.overrideWithValue(
            _FakeVetVisitsRepository([visit], onUpdate: updates.add),
          ),
        ],
        child: const MaterialApp(home: VetVisitsScreen(petId: 'p1')),
      ),
    );
    await tester.pumpAndSettle();

    Future<void> tap(Finder target) async {
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tap(find.byIcon(Icons.edit_outlined));
    expect(find.text('Rappel la veille vers 18 h et le jour même vers 9 h'), findsOneWidget);
    await tap(find.text('Choisir une heure'));
    // The clock starts at 10:00, a likely time.
    await tap(find.text('OK'));
    expect(find.text('10 h'), findsOneWidget);
    await tap(find.text('Enregistrer'));
    expect(updates.last.time, const TimeOfDay(hour: 10, minute: 0));

    await tap(find.byIcon(Icons.edit_outlined));
    await tap(find.text('Choisir une heure'));
    await tap(find.text('OK'));
    await tap(find.byTooltip("Enlever l'heure"));
    expect(find.text('Choisir une heure'), findsOneWidget);
    await tap(find.text('Enregistrer'));
    expect(updates.last.time, isNull);
  });
}

class _FakeVetVisitsRepository implements VetVisitsRepository {
  _FakeVetVisitsRepository(this.visits, {required this.onUpdate});

  final List<VetVisit> visits;
  final void Function(VetVisit) onUpdate;

  @override
  Future<List<VetVisit>> fetchForPet(String petId) async => visits;

  @override
  Future<void> create(VetVisit visit) async {}

  @override
  Future<void> update(VetVisit visit) async => onUpdate(visit);

  @override
  Future<void> delete(String id) async {}
}
