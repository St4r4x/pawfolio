import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/providers/reminders_provider.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/screens/reminders/reminders_screen.dart';

import '../due_item.dart';

void main() {
  testWidgets('groups reminders into Aujourd\'hui / Cette semaine / Plus tard', (tester) async {
    final now = DateTime.now();
    final items = [
      dueItem('Vaccin', now),
      dueItem('Poids', now.add(const Duration(days: 3)), petId: 'p2', petName: 'Mia'),
      dueItem('RDV', now.add(const Duration(days: 30))),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [upcomingRemindersProvider.overrideWith((ref) async => items)],
        child: const MaterialApp(home: RemindersScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text("Aujourd'hui"), findsOneWidget);
    expect(find.text("Rex · aujourd'hui"), findsOneWidget);
    expect(find.text('Cette semaine'), findsOneWidget);
    expect(find.text('Plus tard'), findsOneWidget);
    expect(find.text('Vaccin'), findsOneWidget);
    expect(find.text('Poids'), findsOneWidget);
    expect(find.text('RDV'), findsOneWidget);
    // It is too early to do anything about the last one.
    expect(find.text('Fait'), findsNWidgets(2));
    expect(find.text('Reporter'), findsNWidgets(2));
  });

  testWidgets('lists overdue reminders first, in their own section', (tester) async {
    final now = DateTime.now();
    final items = [
      dueItem('Rage', DateTime(now.year, now.month, now.day - 3)),
      dueItem('Typhus', now, petId: 'p2', petName: 'Mia'),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [upcomingRemindersProvider.overrideWith((ref) async => items)],
        child: const MaterialApp(home: RemindersScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Rex · 3 jours de retard'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('En retard')).dy,
      lessThan(tester.getTopLeft(find.text("Aujourd'hui")).dy),
    );
  });

  testWidgets('shows an empty state when there are no reminders', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [upcomingRemindersProvider.overrideWith((ref) async => <DueItem>[])],
        child: const MaterialApp(home: RemindersScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Aucun rappel à venir'), findsOneWidget);
  });
}
