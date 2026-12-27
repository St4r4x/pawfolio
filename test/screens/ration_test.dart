import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pawfolio/body_shape.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/models/ration.dart';
import 'package:pawfolio/models/weight_entry.dart';
import 'package:pawfolio/providers/clock_provider.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/providers/reminders_provider.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/screens/pet_detail/pet_detail_screen.dart';
import 'package:pawfolio/screens/ration/ration_screen.dart';
import 'package:pawfolio/weights.dart';
import 'package:pawfolio/widgets/labeled_field.dart';

import '../fake_records.dart';

final _now = DateTime(2026, 12, 24);

Pet _rex({
  String species = 'dog',
  DateTime? birthDate,
  bool noBirthDate = false,
  bool? neutered = true,
  WeightRange? target,
  BodyShape? shape,
}) => Pet(
  id: 'p1',
  ownerId: 'u1',
  name: 'Rex',
  species: species,
  neutered: neutered,
  targetWeight: target,
  bodyCheck: shape == null ? null : (shape: shape, on: DateTime(2026, 12, 3)),
  birthDate: noBirthDate ? null : birthDate ?? DateTime(2021, 5, 2),
);

WeightEntry _weight(double kg, [DateTime? on]) => WeightEntry(
  id: 'w1',
  petId: 'p1',
  weightKg: kg,
  recordedAt: on ?? DateTime(2026, 12, 20),
);

const _dry = Ration(
  petId: 'p1',
  food: PetFood.dry,
  meals: 2,
  dryKcal: 380,
  activity: PetActivity.normal,
);

void main() {
  late FakeRecords records;
  setUp(() => records = FakeRecords(weights: [_weight(32)]));

  Future<void> open(WidgetTester tester, {Pet? pet, String at = '/pets/p1/ration'}) async {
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
          clockProvider.overrideWithValue(() => _now),
          petsProvider.overrideWith((ref) async => [pet ?? _rex()]),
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
                  GoRoute(path: 'ration', builder: (_, _) => const RationScreen(petId: 'p1')),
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
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  Finder field(String label) =>
      find.descendant(of: find.widgetWithText(LabeledField, label), matching: find.byType(TextField));

  testWidgets('how much to give, once told what is in the bowl', (tester) async {
    await open(tester);
    await tap(tester, 'Calculer sa ration');
    await tap(tester, 'Calculer sa ration');
    expect(find.text('Choisis son activité.'), findsOneWidget);
    await tap(tester, 'Normale');
    expect(find.text("D'une à trois heures de sortie par jour"), findsOneWidget);
    await tap(tester, 'Plus de détails');
    await tester.enterText(field('Marque'), 'Medium Adult');
    await tester.enterText(field('Calories des croquettes'), '38');
    await tap(tester, 'Calculer sa ration');
    expect(find.textContaining('Vérifie les calories des croquettes'), findsOneWidget);
    // As bags sometimes say it, for a kilogram.
    await tester.enterText(field('Calories des croquettes'), '3 800');
    await tap(tester, 'Calculer sa ration');

    expect(records.rations.rows['p1']!.dryKcal, 380);
    expect(find.text('Medium Adult'), findsOneWidget);
    expect(find.text('400\u00a0g de croquettes'), findsOneWidget);
    expect(find.text('par jour, en 2 repas de 200\u00a0g'), findsOneWidget);
    expect(
      find.text('1\u00a0510\u00a0kcal par jour, pour 32 kg, 5\u00a0ans, stérilisé, activité normale.'),
      findsOneWidget,
    );
    expect(find.textContaining('calories moyennes'), findsNothing);
  });

  testWidgets('the label is enough when the bag gives no kcal', (tester) async {
    await open(tester);
    await tap(tester, 'Calculer sa ration');
    await tap(tester, 'Plus de détails');
    await tap(tester, "Pas écrit sur l'emballage ?");
    for (final (name, percent) in [
      ('Protéines', '26'),
      ('Matières grasses', '15'),
      ('Fibres', '3'),
      ('Cendres', '7,5'),
    ]) {
      await tester.enterText(field(name), percent);
    }
    expect(tester.widget<TextField>(field('Calories des croquettes')).controller!.text, '');
    await tester.enterText(field('Humidité'), '10');
    await tap(tester, 'Calme');
    await tap(tester, 'Calculer sa ration');
    // 91 + 127.5 + 3.5 × 38.5
    expect(records.rations.rows['p1']!.dryKcal, 353);
  });

  testWidgets('wet food, with dry food for the rest of the day', (tester) async {
    records = FakeRecords(weights: [_weight(4)]);
    await open(tester, pet: _rex(species: 'cat'));
    await tap(tester, 'Calculer sa ration');
    await tap(tester, 'Les deux');
    await tap(tester, 'Normale');
    expect(find.text('Joue tous les jours, ou sort un peu'), findsOneWidget);
    await tap(tester, 'Calculer sa ration');
    expect(find.textContaining('Indique combien de pâtée'), findsOneWidget);
    await tester.enterText(field('Pâtée par jour'), '85');
    await tap(tester, 'Calculer sa ration');
    // 238 kcal, of which 76 from wet food, with average figures.
    expect(find.text('85\u00a0g de pâtée et 44\u00a0g de croquettes'), findsOneWidget);
    expect(find.textContaining('calories moyennes'), findsOneWidget);
  });

  testWidgets('a puppy is not asked how much it moves, and is to be weighed often', (tester) async {
    records = FakeRecords(weights: [_weight(12)]);
    await open(tester, pet: _rex(birthDate: DateTime(2026, 8, 1)));
    await tap(tester, 'Calculer sa ration');
    expect(find.text('Son activité'), findsNothing);
    await tap(tester, 'Calculer sa ration');
    expect(records.rations.rows['p1']!.meals, 3);
    expect(find.textContaining('toutes les deux semaines'), findsOneWidget);
    expect(find.textContaining('Stérilisation inconnue'), findsNothing);
  });

  testWidgets('says what would make it better', (tester) async {
    records = FakeRecords(weights: [_weight(36, DateTime(2026, 3, 1))], rations: [_dry]);
    await open(tester, pet: _rex(noBirthDate: true, neutered: null, target: (min: 30, max: 32)));
    expect(find.textContaining('Dernière pesée le 1er mars 2026'), findsOneWidget);
    expect(find.textContaining('calculée pour 32 kg, le haut de son poids cible'), findsOneWidget);
    expect(find.textContaining("celle d'un adulte"), findsOneWidget);
    await tester.ensureVisible(find.text('Compléter sa fiche').last);
    await tester.tap(find.text('Compléter sa fiche').last);
    await tester.pumpAndSettle();
    expect(find.text('Modifier Rex'), findsOneWidget);
  });

  testWidgets('does not keep it too round without a word', (tester) async {
    records = FakeRecords(weights: [_weight(36)], rations: [_dry]);
    await open(tester, pet: _rex(shape: BodyShape.round));
    expect(find.textContaining('Trop rond le 3 déc. 2026'), findsOneWidget);
    await tap(tester, 'Noter son poids cible');
    expect(find.text('Poids cible'), findsOneWidget);

    await open(tester, pet: _rex(shape: BodyShape.thin));
    expect(find.textContaining('Une maigreur peut cacher autre chose'), findsOneWidget);
    await open(tester, pet: _rex(shape: BodyShape.ideal));
    expect(find.textContaining('le 3 déc. 2026'), findsNothing);
    // The target says it better.
    await open(tester, pet: _rex(shape: BodyShape.round, target: (min: 30, max: 32)));
    expect(find.textContaining('Trop rond'), findsNothing);
    expect(find.textContaining('le haut de son poids cible'), findsOneWidget);
  });

  testWidgets('is adjusted by what the scales say', (tester) async {
    records = FakeRecords(weights: [_weight(32)], rations: [_dry]);
    await open(tester);
    await tap(tester, 'Moins');
    expect(find.text('−5\u00a0% par rapport au calcul'), findsOneWidget);
    expect(find.text('380\u00a0g de croquettes'), findsOneWidget);
    records.rations.failure = StateError('down');
    await tap(tester, 'Moins');
    expect(find.byType(SnackBar), findsOneWidget);
    expect(records.rations.rows['p1']!.adjustment, -5);

    records.rations.failure = null;
    records.rations.rows['p1'] = _dry.adjustedTo(-30);
    await open(tester);
    final less = find.ancestor(
      of: find.text('Moins'),
      matching: find.bySubtype<FilledButton>(),
    );
    expect(tester.widget<FilledButton>(less).onPressed, isNull);
  });

  testWidgets('needs a weight first, and a weaned pet', (tester) async {
    records = FakeRecords();
    await open(tester);
    await tap(tester, 'Peser Rex');
    expect(find.text('Nouvelle pesée'), findsOneWidget);

    records = FakeRecords(weights: [_weight(2)], rations: [_dry]);
    await open(tester, pet: _rex(birthDate: DateTime(2026, 11, 20)));
    expect(find.text('Encore trop jeune'), findsOneWidget);
  });

  testWidgets('is deleted, and brought back', (tester) async {
    records = FakeRecords(weights: [_weight(32)], rations: [_dry]);
    await open(tester);
    await tap(tester, 'Modifier');
    await tester.tap(find.byTooltip("Plus d'actions"));
    await tester.pumpAndSettle();
    await tap(tester, 'Supprimer sa ration');
    expect(records.rations.rows, isEmpty);
    await tap(tester, 'Annuler');
    expect(records.rations.rows, hasLength(1));
  });

  testWidgets("the pet's page leads to it, for a dog or a cat", (tester) async {
    await open(tester, at: '/pets/p1');
    expect(find.text('Ration'), findsOneWidget);
    records = FakeRecords(weights: [_weight(32)], rations: [_dry]);
    await open(tester, at: '/pets/p1');
    await tap(tester, '400\u00a0g de croquettes par jour');
    expect(find.text('en 2 repas de 200\u00a0g'), findsOneWidget);
    await open(tester, pet: _rex(species: 'rabbit'), at: '/pets/p1');
    expect(find.text('Ration'), findsNothing);
  });
}
