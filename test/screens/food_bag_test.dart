import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' show ClientException;
import 'package:pawfolio/models/expense.dart';
import 'package:pawfolio/models/food_bag.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/models/ration.dart';
import 'package:pawfolio/models/weight_entry.dart';
import 'package:pawfolio/providers/clock_provider.dart';
import 'package:pawfolio/providers/current_user_id_provider.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/providers/reminders_provider.dart';
import 'package:pawfolio/providers/weight_entries_provider.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/repositories/reminders_repository.dart';
import 'package:pawfolio/screens/ration/ration_screen.dart';
import 'package:pawfolio/screens/reminders/reminders_screen.dart';
import 'package:pawfolio/widgets/labeled_field.dart';

import '../due_item.dart';
import '../fake_records.dart';

Pet _cat(String id, String name, {DateTime? diedOn}) => Pet(
  id: id,
  ownerId: 'u1',
  name: name,
  species: 'cat',
  neutered: true,
  birthDate: DateTime(2021, 5, 2),
  diedOn: diedOn,
);

/// 60 g a day for a cat of 4 kg.
Ration _dry(String petId) => Ration(
  petId: petId,
  food: PetFood.dry,
  meals: 2,
  dryKcal: 400,
  activity: PetActivity.normal,
);

class _NoReminders implements RemindersRepository {
  @override
  Future<List<DueItem>> fetchUpcoming(Map<String, String> petNamesById, {DateTime? now}) async =>
      const [];
}

void main() {
  late FakeRecords records;
  late List<Pet> pets;

  setUp(() {
    pets = [_cat('p1', 'Mia'), _cat('p2', 'Félix'), _cat('p3', 'Nala')];
    records = FakeRecords(
      rations: [_dry('p1'), _dry('p2')],
      weights: [
        for (final id in ['p1', 'p2'])
          WeightEntry(id: 'w$id', petId: id, weightKg: 4, recordedAt: inDays(-3)),
      ],
    );
  });

  Future<ProviderContainer> open(WidgetTester tester, Widget page) async {
    tester.view
      ..physicalSize = const Size(400, 2200)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          ...records.overrides,
          currentUserIdProvider.overrideWith((ref) => Stream.value('u1')),
          clockProvider.overrideWithValue(DateTime.now),
          petsProvider.overrideWith((ref) async => pets),
          remindersRepositoryProvider.overrideWithValue(_NoReminders()),
        ],
        child: MaterialApp(home: page),
      ),
    );
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.byType(page.runtimeType)));
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  Finder field(String label) =>
      find.descendant(of: find.widgetWithText(LabeledField, label), matching: find.byType(TextField));

  FoodBag bag({int left = 600, int days = 0, List<String> others = const []}) => FoodBag(
    petId: 'p1',
    others: others,
    bagGrams: 3000,
    leftGrams: left,
    countedOn: inDays(-days),
  );

  testWidgets('a bag that was just opened', (tester) async {
    await open(tester, const RationScreen(petId: 'p1'));
    await tap(tester, 'Suivre son sac de croquettes');
    await tap(tester, 'Enregistrer');
    expect(find.text('Indique ce que pèse un sac plein, par exemple 12.'), findsOneWidget);
    await tester.enterText(field('Un sac plein pèse'), '3');
    await tester.pump();
    // 60 g a day.
    expect(find.textContaining('De quoi tenir environ 50 jours, jusque vers le '), findsOneWidget);
    await tap(tester, 'Enregistrer');

    final saved = records.foodBags.rows['p1']!;
    expect((saved.bagGrams, saved.leftGrams, saved.countedOn), (3000, 3000, inDays(0)));
    expect(find.text('Il en reste pour environ 50 jours'), findsOneWidget);
    expect(find.textContaining(' : environ 3\u00a0kg, à 60\u00a0g par jour.'), findsOneWidget);
  });

  testWidgets('one that is started, and that two of them eat from', (tester) async {
    final container = await open(tester, const RationScreen(petId: 'p1'));
    await tap(tester, 'Suivre son sac de croquettes');
    // Nobody knows how much she eats.
    expect(find.text('Nala : calcule d\'abord sa ration'), findsOneWidget);
    expect(find.widgetWithText(FilterChip, 'Nala'), findsNothing);
    await tester.enterText(field('Un sac plein pèse'), '3');
    await tester.enterText(field("Il en reste, s'il est entamé (facultatif)"), 'un peu');
    await tap(tester, 'Enregistrer');
    expect(find.textContaining("Vérifie ce qu'il en reste"), findsOneWidget);
    await tester.enterText(field("Il en reste, s'il est entamé (facultatif)"), '1,2');
    await tap(tester, 'Félix');
    expect(find.textContaining('De quoi tenir environ 10 jours'), findsOneWidget);
    await tap(tester, 'Enregistrer');

    expect(records.foodBags.rows['p1']!.others, ['p2']);
    expect(find.text('Le sac de Mia et Félix'), findsOneWidget);
    final items = await container.read(upcomingRemindersProvider.future);
    expect((items.single.petName, items.single.dueDate), ('Mia et Félix', inDays(10)));

    // It is the same one on the other's page, from which it can be left.
    await open(tester, const RationScreen(petId: 'p2'));
    expect(find.text('Le sac de Mia et Félix'), findsOneWidget);
    await tap(tester, 'Corriger');
    await tap(tester, 'Félix');
    await tap(tester, 'Enregistrer');
    expect(records.foodBags.rows['p1']!.others, isEmpty);
    expect(find.text('Suivre son sac de croquettes'), findsOneWidget);
  });

  testWidgets('a pet that already has a bag is not offered another one', (tester) async {
    records.foodBags.rows['p1'] = bag();
    await open(tester, const RationScreen(petId: 'p2'));
    await tap(tester, 'Suivre son sac de croquettes');
    expect(find.widgetWithText(FilterChip, 'Mia'), findsNothing);
  });

  testWidgets('what was bought adds to what is left, and to what is spent', (tester) async {
    records.foodBags.rows['p1'] = bag(days: 5);
    await open(tester, const RemindersScreen());
    expect(find.textContaining('il en reste pour environ 5 jours', findRichText: true), findsOneWidget);
    await tap(tester, 'Racheté');
    expect(find.text('Croquettes rachetées'), findsOneWidget);
    // The same bag as last time: 300 g and 3 kg.
    expect(
      find.textContaining('Avec ce qui reste, de quoi tenir environ 55 jours'),
      findsOneWidget,
    );
    await tester.enterText(field('Prix (facultatif)'), '24,90');
    await tap(tester, 'Enregistrer');

    final saved = records.foodBags.rows['p1']!;
    expect((saved.leftGrams, saved.countedOn), (3300, inDays(0)));
    final spent = records.expenses.rows.single;
    expect((spent.petId, spent.kind, spent.price), ('p1', ExpenseKind.food, 24.9));
    expect(spent.label, 'Croquettes 3\u00a0kg');
    expect(find.text('Stock noté pour Mia.'), findsOneWidget);
    expect(find.text('Aucun rappel à venir'), findsOneWidget);
  });

  testWidgets('tried again after a failure, it is only added once', (tester) async {
    records.foodBags.rows['p1'] = bag(days: 5);
    records.expenses.failure = Exception('non');
    await open(tester, const RationScreen(petId: 'p1'));
    await tap(tester, 'Racheté');
    await tester.enterText(field('Prix (facultatif)'), '24,90');
    await tap(tester, 'Enregistrer');
    expect(records.foodBags.rows['p1']!.leftGrams, 3300);
    records.expenses.failure = null;
    await tap(tester, 'Enregistrer');
    expect(records.foodBags.rows['p1']!.leftGrams, 3300);
    expect(records.expenses.rows, hasLength(1));
  });

  testWidgets('what is left can be corrected, and the bag forgotten', (tester) async {
    records.foodBags.rows['p1'] = bag(left: 0, days: 30);
    await open(tester, const RationScreen(petId: 'p1'));
    expect(find.text('Le sac devrait être vide'), findsOneWidget);
    expect(find.text('Tu en as racheté ? Dis-le ici, et le compte repart.'), findsOneWidget);
    await tap(tester, 'Corriger');
    await tester.enterText(field('Il en reste'), '0,6');
    await tap(tester, 'Enregistrer');
    expect(find.text('Il en reste pour environ 10 jours'), findsOneWidget);

    await tap(tester, 'Corriger');
    await tester.tap(find.byTooltip("Plus d'actions"));
    await tester.pumpAndSettle();
    await tap(tester, 'Ne plus suivre ce sac');
    expect(records.foodBags.rows, isEmpty);
    expect(find.text('Suivre son sac de croquettes'), findsOneWidget);
    await tap(tester, 'Annuler');
    expect(records.foodBags.rows['p1']!.leftGrams, 600);
  });

  testWidgets('one that died no longer counts, and the other keeps the bag', (tester) async {
    pets[0] = _cat('p1', 'Mia', diedOn: inDays(-1));
    records.foodBags.rows['p1'] = bag(others: ['p2', 'gone']);
    final container = await open(tester, const RationScreen(petId: 'p2'));
    expect(find.text('Son sac de croquettes'), findsOneWidget);
    final item = (await container.read(upcomingRemindersProvider.future)).single;
    expect((item.petId, item.petName, item.recordId), ('p2', 'Félix', 'p1'));
  });

  testWidgets('its day follows the weight', (tester) async {
    records.foodBags.rows['p1'] = bag();
    final container = await open(tester, const RationScreen(petId: 'p1'));
    expect(find.text('Il en reste pour environ 10 jours'), findsOneWidget);
    // The latest first, as the server gives them.
    records.weights.rows.insert(
      0,
      WeightEntry(id: 'w3', petId: 'p1', weightKg: 6, recordedAt: inDays(0)),
    );
    container.invalidate(weightEntriesProvider('p1'));
    await tester.pumpAndSettle();
    expect(find.text('Il en reste pour environ 7 jours'), findsOneWidget);
    final item = (await container.read(upcomingRemindersProvider.future)).single;
    expect(item.dueDate, inDays(7));
  });

  testWidgets('nothing of it for a pet that only eats wet food', (tester) async {
    records.rations.rows['p1'] = const Ration(petId: 'p1', food: PetFood.wet, meals: 2);
    await open(tester, const RationScreen(petId: 'p1'));
    expect(find.textContaining('son sac'), findsNothing);
  });

  testWidgets('without an answer, the other reminders still come', (tester) async {
    records.foodBags.failure = ClientException('Failed host lookup');
    final container = await open(tester, const RemindersScreen());
    expect(await container.read(upcomingRemindersProvider.future), isEmpty);
    expect(find.text('Aucun rappel à venir'), findsOneWidget);
  });
}
