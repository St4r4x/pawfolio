import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/models/treatment.dart';
import 'package:pawfolio/providers/clock_provider.dart';
import 'package:pawfolio/providers/current_user_id_provider.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/providers/reminders_provider.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/screens/reminders/reminders_screen.dart';

import '../due_item.dart';
import '../fake_records.dart';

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

  group('with several pets', () {
    Future<List<DueItem>> open(WidgetTester tester, List<DueItem> items) async {
      final shown = [...items];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            petsProvider.overrideWith(
              (ref) async => const [
                Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: 'dog'),
                Pet(id: 'p2', ownerId: 'u1', name: 'Mia', species: 'cat'),
                Pet(id: 'p3', ownerId: 'u1', name: 'Noisette', species: 'rabbit'),
              ],
            ),
            upcomingRemindersProvider.overrideWith((ref) async => [...shown]),
          ],
          child: const MaterialApp(home: RemindersScreen()),
        ),
      );
      await tester.pumpAndSettle();
      return shown;
    }

    testWidgets('can show those of one pet only, in the calendar too', (tester) async {
      final items = await open(tester, [
        dueItem('Rage', inDays(0)),
        dueItem('Typhus', inDays(0), petId: 'p2', petName: 'Mia'),
      ]);
      // Nothing to do for the third one.
      expect(find.widgetWithText(ChoiceChip, 'Noisette'), findsNothing);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Mia'));
      await tester.pumpAndSettle();
      expect(find.text('Typhus'), findsOneWidget);
      expect(find.text('Rage'), findsNothing);
      await tester.tap(find.byTooltip('Voir le calendrier'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(ChoiceChip, 'Mia'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('1 rappel')), findsOneWidget);
      await tester.tap(find.byTooltip('Voir la liste'));

      // Its last one done, the others are back.
      items.removeLast();
      ProviderScope.containerOf(
        tester.element(find.byType(RemindersScreen)),
      ).invalidate(upcomingRemindersProvider);
      await tester.pumpAndSettle();
      expect(find.text('Rage'), findsOneWidget);
      expect(find.byType(ChoiceChip), findsNothing);
    });

    testWidgets('has nothing to choose when only one has reminders', (tester) async {
      await open(tester, [dueItem('Rage', inDays(0))]);
      expect(find.byType(ChoiceChip), findsNothing);
    });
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

  group('the calendar', () {
    final today = DateTime(2026, 12, 24);

    Future<void> openCalendar(WidgetTester tester, List<DueItem> items) async {
      tester.view
        ..physicalSize = const Size(400, 1000)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            clockProvider.overrideWithValue(() => today),
            petsProvider.overrideWith((ref) async => <Pet>[]),
            upcomingRemindersProvider.overrideWith((ref) async => items),
          ],
          child: const MaterialApp(home: RemindersScreen()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Voir le calendrier'));
      await tester.pumpAndSettle();
    }

    Future<void> tap(WidgetTester tester, Finder finder) async {
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    testWidgets('shows what is due on the day picked', (tester) async {
      await openCalendar(tester, [
        dueItem('Rage', DateTime(2026, 11, 19)),
        dueItem('Typhus', DateTime(2026, 12, 31), petName: 'Mia'),
        dueItem('Contrôle', DateTime(2027, 1, 12), source: ReminderSource.vetVisit),
        dueItem('Leucose', DateTime(2027, 1, 12)),
      ]);
      expect(find.text('Décembre 2026'), findsOneWidget);
      expect(find.text('Jeudi 24 décembre'), findsOneWidget);
      expect(find.text('Rien de prévu ce jour-là.'), findsOneWidget);
      expect(find.bySemanticsLabel("Jeudi 24 décembre, aujourd'hui"), findsOneWidget);

      await tap(tester, find.bySemanticsLabel('Jeudi 31 décembre, 1 rappel'));
      expect(find.text('Typhus'), findsOneWidget);

      // The first day with something to do.
      await tap(tester, find.byTooltip('Mois suivant'));
      expect(find.text('Janvier 2027'), findsOneWidget);
      expect(find.text('Mardi 12 janvier'), findsOneWidget);
      expect(find.bySemanticsLabel('Mardi 12 janvier, 2 rappels'), findsOneWidget);
      expect(find.text('Contrôle'), findsOneWidget);
      expect(find.text('Leucose'), findsOneWidget);
      await tap(tester, find.byTooltip('Mois suivant'));
      expect(find.text('Lundi 1er février'), findsOneWidget);

      // Back to what is late, and no further.
      for (var i = 0; i < 3; i++) {
        await tap(tester, find.byTooltip('Mois précédent'));
      }
      expect(find.text('Rage'), findsOneWidget);
      await tap(tester, find.byTooltip('Mois précédent'));
      expect(find.text('Novembre 2026'), findsOneWidget);

      await tap(tester, find.byTooltip('Voir la liste'));
      expect(find.text('En retard'), findsOneWidget);
    });

    testWidgets('has every day of a treatment, until the last', (tester) async {
      final course = Treatment(
        id: 't1',
        petId: 'p1',
        type: 'antibiotic',
        name: 'Amoxicilline',
        amount: '1 comprimé',
        dateGiven: DateTime(2026, 12, 23),
        lastDay: DateTime(2026, 12, 27),
        doseTimes: const [TimeOfDay(hour: 8, minute: 0), TimeOfDay(hour: 20, minute: 0)],
      );
      await openCalendar(tester, [
        DueItem.nextDose(course, petName: 'Rex', now: today.add(const Duration(hours: 9)))!,
      ]);
      expect(find.text('Amoxicilline, 1\u00a0comprimé'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('traitement en cours')), findsNWidgets(3));

      await tap(tester, find.bySemanticsLabel('Dimanche 27 décembre, traitement en cours'));
      expect(find.text('Rex · 8 h et 20 h'), findsOneWidget);
      await tap(tester, find.bySemanticsLabel('Lundi 28 décembre'));
      expect(find.text('Rien de prévu ce jour-là.'), findsOneWidget);
    });
  });

  testWidgets('something can be added for any pet', (tester) async {
    final records = FakeRecords();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...records.overrides,
          petsProvider.overrideWith(
            (ref) async => const [
              Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: 'dog'),
              Pet(id: 'p2', ownerId: 'u1', name: 'Mia', species: 'cat'),
            ],
          ),
          upcomingRemindersProvider.overrideWith((ref) async => <DueItem>[]),
        ],
        child: const MaterialApp(home: RemindersScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Ajouter'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mia'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Un vaccin'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Typhus');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(records.vaccinations.rows.single.petId, 'p2');
  });

  testWidgets('without a pet, that comes first', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          petsProvider.overrideWith((ref) async => <Pet>[]),
          currentUserIdProvider.overrideWith((ref) => Stream.value('u1')),
          upcomingRemindersProvider.overrideWith((ref) async => <DueItem>[]),
        ],
        child: const MaterialApp(home: RemindersScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Ajouter'));
    await tester.pumpAndSettle();
    expect(find.text('Nouvel animal'), findsOneWidget);
  });
}
