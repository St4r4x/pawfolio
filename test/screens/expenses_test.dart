import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pawfolio/models/expense.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/models/vaccination.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/providers/reminders_provider.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/screens/pet_detail/pet_detail_screen.dart';
import 'package:pawfolio/screens/records/expenses_screen.dart';
import 'package:pawfolio/widgets/labeled_field.dart';

import '../due_item.dart';
import '../fake_records.dart';

const _rex = Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: 'dog');

Expense _expense(String id, DateTime date, double price, {String? label}) =>
    Expense(id: id, petId: 'p1', date: date, kind: ExpenseKind.food, price: price, label: label);

void main() {
  late FakeRecords records;
  setUp(() => records = FakeRecords());

  Future<void> open(WidgetTester tester, {Pet pet = _rex, String at = '/pets/p1/depenses'}) async {
    tester.view
      ..physicalSize = const Size(400, 1900)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          ...records.overrides,
          petsProvider.overrideWith((ref) async => [pet]),
          upcomingRemindersProvider.overrideWith((ref) async => <DueItem>[]),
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
                    path: 'depenses',
                    builder: (_, _) => const ExpensesScreen(petId: 'p1'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  Finder field(String label) =>
      find.descendant(of: find.widgetWithText(LabeledField, label), matching: find.byType(TextField));

  testWidgets('an expense is noted, corrected, then deleted', (tester) async {
    await open(tester);
    expect(find.text('Aucune dépense'), findsOneWidget);

    await tap(tester, 'Ajouter');
    await tap(tester, 'Enregistrer');
    expect(find.text('Indique le prix.'), findsOneWidget);
    await tester.enterText(field('Prix'), 'cher');
    await tap(tester, 'Enregistrer');
    expect(find.text('Vérifie le prix, par exemple 45,50.'), findsOneWidget);
    await tester.enterText(field('Prix'), '64,90');
    await tester.enterText(field('Détail (facultatif)'), ' Croquettes 12 kg ');
    await tap(tester, 'Enregistrer');
    final saved = records.expenses.rows.single;
    expect((saved.kind, saved.price, saved.label), (ExpenseKind.food, 64.9, 'Croquettes 12 kg'));
    expect(find.text('En ${DateTime.now().year}'), findsOneWidget);
    // The total, and the only line.
    expect(find.text('64,90\u00a0€'), findsNWidgets(2));

    await tap(tester, 'Croquettes 12 kg');
    await tap(tester, 'Autre chose');
    await tester.enterText(field("Ce que c'est"), '');
    await tap(tester, 'Enregistrer');
    expect(find.text("Indique ce que c'est."), findsOneWidget);
    await tester.enterText(field("Ce que c'est"), 'Médaille gravée');
    await tap(tester, 'Enregistrer');
    expect(records.expenses.rows.single.kind, ExpenseKind.other);

    await tap(tester, 'Médaille gravée');
    await tester.tap(find.byTooltip("Plus d'actions"));
    await tester.pumpAndSettle();
    await tap(tester, 'Supprimer cette dépense');
    expect(records.expenses.rows, isEmpty);
    await tap(tester, 'Annuler');
    expect(records.expenses.rows, hasLength(1));
  });

  testWidgets('the prices of health records are there too, and open them', (tester) async {
    records = FakeRecords(
      expenses: [_expense('e1', inDays(0), 45)],
      vaccinations: [
        Vaccination(id: 'v1', petId: 'p1', name: 'Rage', dateAdministered: inDays(0), price: 55),
      ],
    );
    await open(tester);
    expect(find.text('100\u00a0€'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Vaccins')).dy,
      lessThan(tester.getTopLeft(find.text('Alimentation').first).dy),
    );
    await tap(tester, 'Rage');
    expect(find.text('Modifier le vaccin'), findsOneWidget);
  });

  testWidgets('what the insurance gives back is noted later, and leaves the rest', (tester) async {
    records = FakeRecords(
      expenses: [_expense('e1', inDays(0), 45, label: 'Croquettes')],
      vaccinations: [
        Vaccination(id: 'v1', petId: 'p1', name: 'Rage', dateAdministered: inDays(0), price: 55),
      ],
    );
    const label = "Remboursé par l'assurance";
    await open(tester);
    expect(find.textContaining('à ta charge'), findsNothing);
    await tap(tester, 'Ajouter');
    await tester.enterText(field('Prix'), '12');
    await tester.pump();
    expect(find.textContaining(label), findsNothing);
    await tester.tap(find.byTooltip('Fermer'));
    await tester.pumpAndSettle();

    await tap(tester, 'Rage');
    await tester.enterText(field(label), '60');
    await tap(tester, 'Enregistrer');
    expect(find.text('Le remboursement dépasse le prix.'), findsOneWidget);
    await tester.enterText(field(label), 'bientôt');
    await tap(tester, 'Enregistrer');
    expect(find.text('Vérifie le remboursement, par exemple 30.'), findsOneWidget);
    await tester.enterText(field(label), '40,20');
    await tap(tester, 'Enregistrer');
    expect(records.vaccinations.rows.single.reimbursed, 40.2);
    expect(find.text('100\u00a0€'), findsOneWidget);
    expect(
      find.text("40,20\u00a0€ remboursés par l'assurance, 59,80\u00a0€ à ta charge"),
      findsOneWidget,
    );
    expect(find.textContaining('· 40,20\u00a0€ remboursés'), findsOneWidget);

    // Free after all: nothing to give back.
    await tap(tester, 'Rage');
    await tester.enterText(field('Prix'), '');
    await tester.pump();
    expect(field(label), findsNothing);
    await tap(tester, 'Enregistrer');
    final saved = records.vaccinations.rows.single;
    expect((saved.price, saved.reimbursed), (null, null));
  });

  testWidgets('each year has its own total', (tester) async {
    records = FakeRecords(
      expenses: [
        _expense('e1', DateTime(2025, 3, 2), 60, label: 'Sac bleu'),
        _expense('e2', DateTime(2024, 5, 7), 50, label: 'Sac rouge'),
        _expense('e3', DateTime(2024, 2, 7), 48, label: 'Sac vert'),
      ],
    );
    await open(tester);
    expect(find.text('En 2025'), findsOneWidget);
    expect(find.text('Sac rouge'), findsNothing);
    await tap(tester, '2024');
    expect(find.text('98\u00a0€'), findsOneWidget);
    expect(find.text('Mai 2024'), findsOneWidget);
    expect(find.text('Sac bleu'), findsNothing);
  });

  testWidgets("the pet's page leads to it, with the total of the last year", (tester) async {
    await open(tester, at: '/pets/p1');
    expect(find.text('Dépenses'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    records = FakeRecords(expenses: [_expense('e1', DateTime(2025, 3, 2), 60.5)]);
    await open(tester, at: '/pets/p1');
    await tap(tester, '61\u00a0€ en 2025');
    expect(find.text('En 2025'), findsOneWidget);
  });

  testWidgets('a pet that died is not asked for more', (tester) async {
    final pet = Pet(
      id: 'p1',
      ownerId: 'u1',
      name: 'Rex',
      species: 'dog',
      diedOn: DateTime(2026, 12, 3),
    );
    await open(tester, pet: pet, at: '/pets/p1');
    expect(find.text('Dépenses'), findsNothing);
  });
}
