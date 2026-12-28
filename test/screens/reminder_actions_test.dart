import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/body_shape.dart';
import 'package:pawfolio/formatting.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/models/treatment.dart';
import 'package:pawfolio/models/vaccination.dart';
import 'package:pawfolio/models/vet_visit.dart';
import 'package:pawfolio/notifications/notice_tap.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/providers/reminders_provider.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/repositories/pets_repository.dart';
import 'package:pawfolio/screens/home/home_screen.dart';
import 'package:pawfolio/screens/reminders/reminders_screen.dart';
import 'package:pawfolio/weights.dart';

import '../due_item.dart';
import '../fake_records.dart';

class _FakePets extends Fake implements PetsRepository {
  final postponed = <(String, DateTime)>[];

  @override
  Future<void> postponeWeighing(String petId, DateTime until) async =>
      postponed.add((petId, until));

  final plans = <WeighingPlan?>[];

  @override
  Future<void> setWeighing(String petId, WeighingPlan? plan) async => plans.add(plan);

  @override
  Future<void> setBodyCheck(String petId, BodyCheck? check) async {}
}

final _monthly = (every: WeighingRhythm.month, from: inDays(-40));

void main() {
  late FakeRecords records;
  late _FakePets pets;
  late List<DueItem> reminders;
  late int reminderFetches;

  setUp(() {
    // Yearly, and 35 days late.
    final due = inDays(-35);
    records = FakeRecords(
      vaccinations: [
        Vaccination(
          id: 'v1',
          petId: 'p1',
          name: 'Rage',
          dateAdministered: DateTime(due.year - 1, due.month, due.day),
          nextDueDate: due,
          notes: 'Lot A12',
        ),
      ],
      treatments: [
        Treatment(
          id: 't1',
          petId: 'p1',
          type: 'antiparasitic',
          name: 'Collier',
          dateGiven: inDays(-10),
          nextDueDate: inDays(0),
          reference: '340093',
        ),
      ],
      vetVisits: [VetVisit(id: 'r1', petId: 'p1', visitDate: inDays(3), reason: 'Contrôle')],
    );
    reminders = [dueItem('Rage', due, recordId: 'v1')];
    reminderFetches = 0;
    pets = _FakePets();
  });

  Future<void> pump(WidgetTester tester, Widget screen) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          petsRepositoryProvider.overrideWithValue(pets),
          petsProvider.overrideWith(
            (ref) async => [
              Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: 'dog', weighing: _monthly),
            ],
          ),
          upcomingRemindersProvider.overrideWith((ref) async {
            reminderFetches++;
            return [...reminders];
          }),
          ...records.overrides,
        ],
        child: MaterialApp(home: screen),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  /// From what a tap on the line [title] opens.
  Future<void> postpone(WidgetTester tester, [String title = 'Rage']) async {
    await tap(tester, title);
    await tap(tester, 'Reporter');
  }

  testWidgets('from the home screen, two taps deal with a late vaccination', (tester) async {
    final vibrations = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (
      call,
    ) async {
      if (call.method == 'HapticFeedback.vibrate') vibrations.add(call.arguments);
      return null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await pump(tester, const HomeScreen());

    await tap(tester, 'Fait');
    // Settled on the server, the reminder is gone by the time it is reloaded.
    reminders.clear();
    await tap(tester, 'Enregistrer');

    expect(records.vaccinations.renewed, ['v1']);
    final saved = records.vaccinations.rows.last;
    expect(saved.name, 'Rage');
    expect(DateUtils.dateOnly(saved.dateAdministered), inDays(0));
    final today = inDays(0);
    expect(saved.nextDueDate, DateTime(today.year + 1, today.month, today.day));
    // The batch number is that of the last dose.
    expect(saved.notes, isNull);

    expect(reminderFetches, 2);
    expect(find.text('Rien à faire cette semaine'), findsOneWidget);
    expect(find.text("Rage : c'est noté pour Rex."), findsOneWidget);
    expect(vibrations, ['HapticFeedbackType.mediumImpact']);
  });

  testWidgets('a treatment keeps its type and reference', (tester) async {
    reminders = [
      dueItem('Collier', inDays(0), source: ReminderSource.treatment, recordId: 't1'),
    ];
    await pump(tester, const RemindersScreen());

    await tap(tester, 'Fait');
    await tap(tester, 'Enregistrer');

    expect(records.treatments.renewed, ['t1']);
    expect(find.text("Collier : c'est noté pour Rex."), findsOneWidget);
    final saved = records.treatments.rows.last;
    expect((saved.type, saved.name, saved.reference), ('antiparasitic', 'Collier', '340093'));
    expect(DateUtils.dateOnly(saved.dateGiven), inDays(0));
    expect(saved.nextDueDate, inDays(10));
  });

  testWidgets('closing the form without saving changes nothing', (tester) async {
    await pump(tester, const HomeScreen());

    await tap(tester, 'Fait');
    await tester.tap(find.byTooltip('Fermer'));
    await tester.pumpAndSettle();

    expect(records.vaccinations.rows, hasLength(1));
    expect(records.vaccinations.renewed, isEmpty);
    expect(find.textContaining("c'est noté"), findsNothing);
    expect(find.text('Fait'), findsOneWidget);
  });

  testWidgets('a record deleted meanwhile takes its reminder away, with a message', (
    tester,
  ) async {
    records.vaccinations.rows.clear();
    await pump(tester, const HomeScreen());

    reminders.clear();
    await tap(tester, 'Fait');

    expect(find.text("Ce rappel n'existe plus."), findsOneWidget);
    expect(find.text('Rien à faire cette semaine'), findsOneWidget);
  });

  for (final (days, choice) in [(1, "D'un jour"), (7, "D'une semaine")]) {
    testWidgets('"Reporter" $choice counts from today when late, and can be undone', (
      tester,
    ) async {
      await pump(tester, const RemindersScreen());

      await postpone(tester);
      expect(find.text(capitalized(weekdayDate(inDays(days)))), findsOneWidget);
      await tap(tester, choice);

      expect(records.vaccinations.snoozes, [('v1', inDays(days))]);
      expect(find.text('Rappel reporté au ${dayMonth(inDays(days))}'), findsOneWidget);
      expect(reminderFetches, 2);

      await tap(tester, 'Annuler');
      expect(records.vaccinations.snoozes.last, ('v1', inDays(-35)));
      expect(reminderFetches, 3);
    });
  }

  testWidgets('"Reporter" accepts any later date', (tester) async {
    await pump(tester, const RemindersScreen());
    await postpone(tester);
    await tap(tester, 'À une autre date');
    // The calendar opens a week from now.
    await tap(tester, 'OK');
    expect(records.vaccinations.snoozes, [('v1', inDays(7))]);

    // Changing one's mind changes nothing.
    await postpone(tester);
    await tap(tester, 'À une autre date');
    await tap(tester, 'Annuler');
    expect(records.vaccinations.snoozes, hasLength(1));
  });

  testWidgets('a failure to postpone is explained', (tester) async {
    records.vaccinations.failure = Exception('PGRST301');
    await pump(tester, const RemindersScreen());

    await postpone(tester);
    await tap(tester, "D'un jour");

    expect(find.text('Une erreur est survenue, réessaie.'), findsOneWidget);
    expect(find.textContaining('reporté'), findsNothing);
  });

  group('a weighing', () {
    testWidgets('is done by noting the weight', (tester) async {
      reminders = [
        dueItem('Pesée', inDays(-2), source: ReminderSource.weighing, recordId: 'p1'),
      ];
      await pump(tester, const RemindersScreen());
      expect(find.text('Fait'), findsNothing);

      await tap(tester, 'Peser');
      await tester.enterText(find.byType(TextField).first, '32,4');
      reminders.clear();
      await tap(tester, 'Enregistrer');

      expect(records.weights.rows.single.weightKg, 32.4);
      expect(find.text('Aucun rappel à venir'), findsOneWidget);
    });

    testWidgets('can be postponed, and put back', (tester) async {
      reminders = [
        dueItem('Pesée', inDays(-2), source: ReminderSource.weighing, recordId: 'p1'),
      ];
      await pump(tester, const RemindersScreen());

      await postpone(tester, 'Pesée');
      await tap(tester, "D'une semaine");
      expect(pets.postponed, [('p1', inDays(7))]);
      expect(records.treatments.snoozes, isEmpty);

      await tap(tester, 'Annuler');
      expect(pets.postponed.last, ('p1', inDays(-2)));
    });
  });

  group('"Ne plus me le rappeler"', () {
    const label = 'Ne plus me le rappeler';

    Future<void> hold(WidgetTester tester, String text) async {
      await tester.longPress(find.text(text));
      await tester.pumpAndSettle();
    }

    testWidgets('leaves a vaccine in the records, without its date', (tester) async {
      await pump(tester, const RemindersScreen());
      await hold(tester, 'Rage');
      await tap(tester, label);
      expect(records.vaccinations.reminded, [('v1', null, null)]);
      expect(find.text('Rage : plus de rappel pour Rex'), findsOneWidget);
      expect(reminderFetches, 2);

      await tap(tester, 'Annuler');
      expect(records.vaccinations.reminded.last, ('v1', inDays(-35), null));
      expect(reminderFetches, 3);
    });

    testWidgets('does the same for a treatment, and for a weighing', (tester) async {
      reminders = [
        dueItem('Collier', inDays(0), source: ReminderSource.treatment, recordId: 't1'),
        dueItem('Pesée', inDays(-2), source: ReminderSource.weighing, recordId: 'p1'),
      ];
      await pump(tester, const RemindersScreen());
      await hold(tester, 'Collier');
      await tap(tester, label);
      expect(records.treatments.reminded, [('t1', null, null)]);
      await tap(tester, 'Annuler');
      expect(records.treatments.reminded.last, ('t1', inDays(0), null));

      await hold(tester, 'Pesée');
      await tap(tester, label);
      expect(pets.plans, [null]);
      await tap(tester, 'Annuler');
      expect(pets.plans.last, _monthly);
    });

    testWidgets('is explained when it fails', (tester) async {
      records.vaccinations.failure = Exception('PGRST301');
      await pump(tester, const RemindersScreen());
      await hold(tester, 'Rage');
      await tap(tester, label);
      expect(find.text('Une erreur est survenue, réessaie.'), findsOneWidget);
    });

    testWidgets('is not for an appointment, which ends by itself', (tester) async {
      reminders = [
        dueItem('Contrôle', inDays(3), source: ReminderSource.vetVisit, recordId: 'r1'),
      ];
      await pump(tester, const RemindersScreen());
      await hold(tester, 'Contrôle');
      expect(find.text(label), findsNothing);
    });
  });

  group('a button of a notification', () {
    Future<void> tapNotice(WidgetTester tester, NoticeAction action) async {
      ProviderScope.containerOf(tester.element(find.byType(Scaffold).first))
          .read(noticeTapProvider.notifier)
          .set(NoticeTap(action, [(source: ReminderSource.vaccination, recordId: 'v1', dose: null, due: null)]));
      await tester.pumpAndSettle();
    }

    testWidgets('"Fait" opens the form, with the reminders as they are now', (tester) async {
      await pump(tester, const RemindersScreen());
      await tapNotice(tester, NoticeAction.done);
      expect(reminderFetches, 2);

      await tap(tester, 'Enregistrer');
      expect(records.vaccinations.renewed, ['v1']);
      expect(find.text("Rage : c'est noté pour Rex."), findsOneWidget);
    });

    testWidgets('"Reporter" asks until when', (tester) async {
      await pump(tester, const RemindersScreen());
      await tapNotice(tester, NoticeAction.postpone);
      await tap(tester, "D'une semaine");
      expect(records.vaccinations.snoozes.single.$1, 'v1');
    });

    testWidgets('says so when someone else was faster', (tester) async {
      const message = "C'est déjà noté, ou ce rappel n'existe plus.";
      await pump(tester, const RemindersScreen());
      reminders.clear();
      await tapNotice(tester, NoticeAction.done);
      expect(find.text(message), findsOneWidget);
      expect(find.text('Enregistrer'), findsNothing);
    });
  });

  testWidgets('an appointment is changed, not done nor postponed', (tester) async {
    reminders = [
      dueItem('Contrôle', inDays(3), source: ReminderSource.vetVisit, recordId: 'r1'),
    ];
    await pump(tester, const RemindersScreen());

    expect(find.text('Fait'), findsNothing);
    await tap(tester, 'Contrôle');
    expect(find.text('Reporter'), findsNothing);
    await tester.tap(find.text('Modifier').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Contrôle annuel');
    await tap(tester, 'Enregistrer');

    expect(records.vetVisits.rows.single.reason, 'Contrôle annuel');
  });
}
