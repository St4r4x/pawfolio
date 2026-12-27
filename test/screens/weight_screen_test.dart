import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/body_shape.dart';
import 'package:pawfolio/formatting.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/models/weight_entry.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/repositories/pets_repository.dart';
import 'package:pawfolio/screens/records/weight_screen.dart';
import 'package:pawfolio/weights.dart';
import 'package:pawfolio/widgets/empty_state.dart';
import 'package:pawfolio/widgets/record_tile.dart';

import '../due_item.dart';
import '../fake_records.dart';

class _FakePets implements PetsRepository {
  _FakePets(this.target, this.birthDate, {this.weighing});

  WeightRange? target;
  WeighingPlan? weighing;
  BodyCheck? bodyCheck;
  final DateTime? birthDate;

  @override
  Future<List<Pet>> fetchAll() async => [
    Pet(
      id: 'p1',
      ownerId: 'u1',
      name: 'Rex',
      species: 'dog',
      birthDate: birthDate,
      targetWeight: target,
      weighing: weighing,
      bodyCheck: bodyCheck,
    ),
  ];

  @override
  Future<void> setTargetWeight(String petId, WeightRange? range) async => target = range;

  @override
  Future<void> setWeighing(String petId, WeighingPlan? plan) async => weighing = plan;

  @override
  Future<void> setBodyCheck(String petId, BodyCheck? check) async => bodyCheck = check;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _FakePets pets;

  /// One weighing for each of [weights], from the most recent to the oldest.
  Future<void> pumpScreen(
    WidgetTester tester,
    List<(double, DateTime)> weights, {
    WeightRange? target,
    DateTime? birthDate,
    WeighingPlan? weighing,
  }) async {
    pets = _FakePets(target, birthDate, weighing: weighing);
    tester.view
      ..physicalSize = const Size(400, 1200)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          petsRepositoryProvider.overrideWithValue(pets),
          ...FakeRecords(
            weights: [
              for (final (index, (weight, date)) in weights.indexed)
                WeightEntry(id: 'w$index', petId: 'p1', weightKg: weight, recordedAt: date),
            ],
          ).overrides,
        ],
        child: const MaterialApp(home: WeightScreen(petId: 'p1')),
      ),
    );
    await tester.pumpAndSettle();
  }

  LineChartData chart(WidgetTester tester) => tester.widget<LineChart>(find.byType(LineChart)).data;

  testWidgets('shows the last weight and each weighing', (tester) async {
    await pumpScreen(tester, [(13, DateTime(2024, 4)), (12.5, DateTime(2024, 3))]);

    expect(find.text('13 kg'), findsNWidgets(2));
    expect(find.widgetWithText(RecordTile, '12,5 kg'), findsOneWidget);
    expect(find.text('Le 1er avr. 2024 · +0,5 kg en 31 jours'), findsOneWidget);
  });

  testWidgets('draws no curve from a single weighing, or from a single day', (tester) async {
    await pumpScreen(tester, [(12.5, DateTime(2024, 3))]);
    expect(find.byType(LineChart), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await pumpScreen(tester, [(12.6, DateTime(2024, 3)), (12.5, DateTime(2024, 3))]);
    expect(find.byType(LineChart), findsNothing);
    expect(find.textContaining('à des dates différentes'), findsOneWidget);
  });

  testWidgets('spaces the weighings out by date', (tester) async {
    await pumpScreen(tester, [
      (13, DateTime(2024, 5)),
      (12.8, DateTime(2024, 4)),
      (12.5, DateTime(2024, 3, 31)),
    ]);

    expect(chart(tester).lineBarsData.single.spots, const [
      FlSpot(0, 12.5),
      FlSpot(1, 12.8),
      FlSpot(31, 13),
    ]);
  });

  testWidgets('a period leaves the older weighings out of the curve only', (tester) async {
    await pumpScreen(tester, [
      (13, inDays(0)),
      (12.8, inDays(-30)),
      (12.5, inDays(-200)),
      (12, inDays(-900)),
    ]);
    int points() => chart(tester).lineBarsData.single.spots.length;
    expect(points(), 4);

    await tester.tap(find.text('1 an'));
    await tester.pumpAndSettle();
    expect(points(), 3);

    await tester.tap(find.text('3 mois'));
    await tester.pumpAndSettle();
    expect(points(), 2);
    expect(find.byType(RecordTile), findsNWidgets(4));
  });

  testWidgets('offers no period when there is nothing older to hide', (tester) async {
    await pumpScreen(tester, [(13, inDays(0)), (12.8, inDays(-30))]);
    expect(find.text('3 mois'), findsNothing);
  });

  group('target weight', () {
    final weighings = [(33.4, DateTime(2024, 4)), (33.0, DateTime(2024, 3))];

    Future<void> tapAndSettle(WidgetTester tester, String text) async {
      await tester.tap(find.text(text).last);
      await tester.pumpAndSettle();
    }

    testWidgets('none is suggested, only the way to add one', (tester) async {
      await pumpScreen(tester, weighings);

      expect(find.text('Ajoute la fourchette conseillée par ton véto.'), findsOneWidget);
      expect(chart(tester).rangeAnnotations.horizontalRangeAnnotations, isEmpty);
    });

    testWidgets('once set, is on the curve, with how far off the pet is', (tester) async {
      await pumpScreen(tester, weighings);

      await tapAndSettle(tester, 'Poids cible');
      await tester.enterText(find.byType(TextField).first, '30');
      await tester.enterText(find.byType(TextField).last, '32,5');
      await tapAndSettle(tester, 'Enregistrer');

      expect(pets.target, (min: 30.0, max: 32.5));
      expect(find.text('0,9 kg au-dessus'), findsOneWidget);
      expect(find.text('30 à 32,5 kg'), findsOneWidget);
      final data = chart(tester);
      final zone = data.rangeAnnotations.horizontalRangeAnnotations.single;
      expect((zone.y1, zone.y2), (30, 32.5));
      // All of it fits, although every weighing is above.
      expect(data.minY, lessThan(30));
    });

    testWidgets('refuses a range that makes no sense', (tester) async {
      await pumpScreen(tester, weighings);
      await tapAndSettle(tester, 'Poids cible');

      await tester.enterText(find.byType(TextField).first, '30');
      await tapAndSettle(tester, 'Enregistrer');
      expect(find.text('Indique les deux poids, par exemple 4 et 4,5.'), findsOneWidget);

      await tester.enterText(find.byType(TextField).last, '3');
      await tapAndSettle(tester, 'Enregistrer');
      expect(find.text('Le minimum doit être plus petit que le maximum.'), findsOneWidget);
      expect(pets.target, isNull);
    });

    testWidgets('can be removed, and put back', (tester) async {
      await pumpScreen(tester, weighings, target: (min: 32, max: 34));
      expect(find.text('Dans la cible'), findsOneWidget);

      await tapAndSettle(tester, 'Poids cible');
      await tester.tap(find.byTooltip("Plus d'actions"));
      await tester.pumpAndSettle();
      await tapAndSettle(tester, 'Retirer la cible');
      expect(pets.target, isNull);
      expect(find.text('Dans la cible'), findsNothing);

      await tapAndSettle(tester, 'Annuler');
      expect(pets.target, (min: 32.0, max: 34.0));
      expect(find.text('Dans la cible'), findsOneWidget);
    });
  });

  group('its shape', () {
    Future<void> tapAndSettle(WidgetTester tester, String text) async {
      await tester.ensureVisible(find.text(text).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(text).last);
      await tester.pumpAndSettle();
    }

    testWidgets('is chosen from three, with what to do about it', (tester) async {
      await pumpScreen(tester, [(13, inDays(-10))]);
      await tapAndSettle(tester, 'Silhouette');
      await tapAndSettle(tester, 'Enregistrer');
      expect(find.text('Choisis la silhouette qui lui ressemble.'), findsOneWidget);

      expect(find.textContaining('combien lui faire perdre'), findsNothing);
      await tapAndSettle(tester, 'Trop rond');
      expect(find.textContaining('combien lui faire perdre'), findsOneWidget);
      await tapAndSettle(tester, 'Enregistrer');

      expect(pets.bodyCheck, (shape: BodyShape.round, on: inDays(0)));
      expect(find.textContaining('Trop rond, le '), findsOneWidget);
    });

    testWidgets('needs no scales', (tester) async {
      await pumpScreen(tester, []);
      await tapAndSettle(tester, 'Vérifier sa silhouette');
      await tapAndSettle(tester, 'Bien');
      await tapAndSettle(tester, 'Enregistrer');
      expect(find.text('Silhouette : bien'), findsOneWidget);
    });

    testWidgets('can be removed, and put back as it was', (tester) async {
      await pumpScreen(tester, [(13, inDays(-10))]);
      final check = (shape: BodyShape.thin, on: DateTime(2026, 3, 2));
      pets.bodyCheck = check;
      ProviderScope.containerOf(
        tester.element(find.byType(WeightScreen)),
      ).invalidate(petsProvider);
      await tester.pumpAndSettle();

      await tapAndSettle(tester, 'Silhouette');
      await tester.tap(find.byTooltip("Plus d'actions"));
      await tester.pumpAndSettle();
      await tapAndSettle(tester, 'Retirer la silhouette');
      expect(pets.bodyCheck, isNull);
      await tapAndSettle(tester, 'Annuler');
      expect(pets.bodyCheck, check);
    });
  });

  group('the weighing reminder', () {
    Future<void> tapAndSettle(WidgetTester tester, String text) async {
      await tester.ensureVisible(find.text(text).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(text).last);
      await tester.pumpAndSettle();
    }

    testWidgets('is asked for, and stopped, from the weight page', (tester) async {
      await pumpScreen(tester, [(13, inDays(-10))]);
      await tapAndSettle(tester, 'Rappel de pesée');
      expect(find.text('Pas de rappel'), findsOneWidget);

      await tapAndSettle(tester, 'Chaque mois');
      final next = addMonths(inDays(-10), 1);
      expect(find.text('Prochaine pesée le ${shortDate(next)}'), findsOneWidget);
      await tapAndSettle(tester, 'Enregistrer');
      expect(pets.weighing, (every: WeighingRhythm.month, from: inDays(0)));
      expect(find.text('Chaque mois, prochaine fois le ${shortDate(next)}'), findsOneWidget);

      await tapAndSettle(tester, 'Rappel de pesée');
      await tapAndSettle(tester, 'Jamais');
      await tapAndSettle(tester, 'Enregistrer');
      expect(pets.weighing, isNull);
      expect(find.text('Pour ne pas oublier de le peser.'), findsOneWidget);
    });

    testWidgets('stays postponed when nothing is changed', (tester) async {
      final plan = (every: WeighingRhythm.week, from: inDays(5));
      await pumpScreen(tester, [(13, inDays(-10))], weighing: plan);
      await tapAndSettle(tester, 'Rappel de pesée');
      await tapAndSettle(tester, 'Enregistrer');
      expect(pets.weighing, plan);
    });
  });

  testWidgets('a puppy is compared with the month before, not with a target', (tester) async {
    await pumpScreen(
      tester,
      [(9, inDays(0)), (8.5, inDays(-7)), (6, inDays(-30))],
      target: (min: 30, max: 33),
      birthDate: inDays(-120),
    );
    expect(find.textContaining('+3 kg en 30 jours'), findsOneWidget);
    expect(find.textContaining('en dessous'), findsNothing);
    expect(find.text("30 à 33 kg, à l'âge adulte"), findsOneWidget);
    expect(chart(tester).rangeAnnotations.horizontalRangeAnnotations, isEmpty);
    expect(find.textContaining('une perte de poids'), findsNothing);
  });

  testWidgets('a puppy that loses weight should see a vet', (tester) async {
    await pumpScreen(tester, [(5.8, inDays(0)), (6, inDays(-30))], birthDate: inDays(-120));
    expect(find.textContaining('Rex grandit encore : une perte de poids'), findsOneWidget);

    // An adult may be on a diet.
    await pumpScreen(tester, [(5.8, inDays(0)), (6, inDays(-30))], birthDate: inDays(-800));
    expect(find.textContaining('une perte de poids'), findsNothing);
  });

  testWidgets('shows an illustrated empty state when there are no entries', (tester) async {
    await pumpScreen(tester, []);

    expect(find.text('Aucune pesée enregistrée'), findsOneWidget);
    expect(find.byType(EmptyState), findsOneWidget);
  });
}
