import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/models/vet_visit.dart';
import 'package:pawfolio/providers/vet_visits_provider.dart';
import 'package:pawfolio/screens/records/vet_visits_screen.dart';
import 'package:pawfolio/widgets/empty_state.dart';

import '../due_item.dart';

void main() {
  testWidgets('shows vet visits for the given pet', (tester) async {
    final visits = [
      VetVisit(id: 'vv1', petId: 'p1', visitDate: DateTime(2024, 4, 10), reason: 'Contrôle annuel'),
      VetVisit(
        id: 'vv2',
        petId: 'p1',
        visitDate: DateTime(2024, 2, 1),
        time: const TimeOfDay(hour: 8, minute: 30),
        reason: 'Détartrage',
      ),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [vetVisitsProvider('p1').overrideWith((ref) async => visits)],
        child: const MaterialApp(home: VetVisitsScreen(petId: 'p1')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Contrôle annuel'), findsOneWidget);
    expect(find.textContaining('1er févr. 2024 à 8 h 30'), findsOneWidget);
  });

  testWidgets('separates what is to come, the next one first, from what is over', (tester) async {
    tester.view
      ..physicalSize = const Size(400, 1200)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    VetVisit visit(String reason, int days, [int? hour]) => VetVisit(
      id: reason,
      petId: 'p1',
      visitDate: inDays(days),
      time: hour == null ? null : TimeOfDay(hour: hour, minute: 0),
      reason: reason,
    );
    Future<List<String>> shown(List<VetVisit> visits) async {
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [vetVisitsProvider('p1').overrideWith((ref) async => visits)],
          child: const MaterialApp(home: VetVisitsScreen(petId: 'p1')),
        ),
      );
      await tester.pumpAndSettle();
      final texts = {'À venir', 'Passés', for (final visit in visits) visit.reason};
      return [
        for (final text in tester.widgetList<Text>(find.byType(Text)))
          if (texts.contains(text.data)) text.data!,
      ];
    }

    // As they come from the database: most recent first.
    expect(
      await shown([
        visit('Loin', 40),
        visit('Demain 14 h', 1, 14),
        visit('Demain 9 h', 1, 9),
        visit("Aujourd'hui", 0),
        visit('Hier', -1),
        visit('Avant', -30),
      ]),
      ['À venir', "Aujourd'hui", 'Demain 9 h', 'Demain 14 h', 'Loin', 'Passés', 'Hier', 'Avant'],
    );
    expect(await shown([visit('Loin', 40)]), ['À venir', 'Loin']);
    // Nothing to tell apart.
    expect(await shown([visit('Hier', -1)]), ['Hier']);
  });

  testWidgets('shows an empty state when there are no visits', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [vetVisitsProvider('p1').overrideWith((ref) async => <VetVisit>[])],
        child: const MaterialApp(home: VetVisitsScreen(petId: 'p1')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Aucun rendez-vous enregistré'), findsOneWidget);
    expect(find.byType(EmptyState), findsOneWidget);
  });
}
