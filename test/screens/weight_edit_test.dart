import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/models/weight_entry.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/providers/weight_entries_provider.dart';
import 'package:pawfolio/repositories/weight_entries_repository.dart';
import 'package:pawfolio/screens/records/weight_form.dart';
import 'package:pawfolio/screens/records/weight_screen.dart';
import 'package:pawfolio/widgets/record_tile.dart';

void main() {
  testWidgets('a weight is in kilograms, even before it is typed', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: Scaffold(body: WeightForm(petId: 'p1')))),
    );
    await tester.pumpAndSettle();
    final unit = find.ancestor(of: find.text('kg'), matching: find.byType(AnimatedOpacity));
    expect(tester.widget<AnimatedOpacity>(unit).opacity, 1);
  });

  testWidgets('a bird is weighed in grams, and kept in kilograms', (tester) async {
    const pet = Pet(id: 'p1', ownerId: 'u1', name: 'Kiwi', species: 'bird');
    final entry = WeightEntry(id: 'w1', petId: 'p1', weightKg: 0.036, recordedAt: DateTime(2024, 3, 1));
    WeightEntry? updated;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          petsProvider.overrideWith((ref) => [pet]),
          weightEntriesRepositoryProvider.overrideWithValue(
            _FakeWeightEntriesRepository([entry], onUpdate: (entry) => updated = entry),
          ),
        ],
        child: const MaterialApp(home: WeightScreen(petId: 'p1')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('36 g'), findsNWidgets(2));

    await tester.tap(find.byType(RecordTile));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, '36'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, '');
    await tester.tap(find.text('Enregistrer'));
    await tester.pump();
    expect(find.text('Indique un poids en grammes, par exemple 35.'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, '34,5');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(updated?.weightKg, 0.0345);
  });

  testWidgets('editing a weight entry pre-fills the sheet and calls update', (tester) async {
    final entry = WeightEntry(id: 'w1', petId: 'p1', weightKg: 12.5, recordedAt: DateTime(2024, 3, 1));
    WeightEntry? updated;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          weightEntriesRepositoryProvider.overrideWithValue(_FakeWeightEntriesRepository(
            [entry],
            onUpdate: (e) => updated = e,
          )),
        ],
        child: const MaterialApp(home: WeightScreen(petId: 'p1')),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(RecordTile));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(TextField, '12,5'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, '13,2');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();

    expect(updated?.weightKg, 13.2);
  });
}

class _FakeWeightEntriesRepository implements WeightEntriesRepository {
  _FakeWeightEntriesRepository(this.entries, {required this.onUpdate});

  final List<WeightEntry> entries;
  final void Function(WeightEntry) onUpdate;

  @override
  Future<List<WeightEntry>> fetchForPet(String petId) async => entries;

  @override
  Future<void> create(WeightEntry entry) async {}

  @override
  Future<void> update(WeightEntry entry) async => onUpdate(entry);

  @override
  Future<void> delete(String id) async {}
}
