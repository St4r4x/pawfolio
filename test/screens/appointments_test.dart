import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/models/pet_document.dart';
import 'package:pawfolio/models/vet_visit.dart';
import 'package:pawfolio/providers/clock_provider.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/providers/reminders_provider.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/screens/home/home_screen.dart';
import 'package:pawfolio/screens/records/vet_visit_form.dart';
import 'package:pawfolio/screens/records/vet_visits_screen.dart';
import 'package:pawfolio/screens/reminders/reminders_screen.dart';
import 'package:pawfolio/widgets/labeled_field.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../due_item.dart';
import '../fake_records.dart';

/// What there is around an appointment: what to ask before, what to note after.
void main() {
  const rex = Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: 'dog');
  late List<Pet> pets;
  late List<DueItem> reminders;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    pets = [rex];
    reminders = [];
  });

  Future<void> open(
    WidgetTester tester,
    Widget screen,
    FakeRecords records, {
    DateTime Function()? now,
  }) async {
    tester.view
      ..physicalSize = const Size(400, 2000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          petsProvider.overrideWith((ref) async => pets),
          upcomingRemindersProvider.overrideWith((ref) async => reminders),
          if (now != null) clockProvider.overrideWithValue(now),
          ...records.overrides,
        ],
        child: MaterialApp(home: screen),
      ),
    );
    await tester.pumpAndSettle();
  }

  VetVisit visit(int days, {String id = 'r1', String? notes, double? price, TimeOfDay? time}) =>
      VetVisit(
        id: id,
        petId: 'p1',
        visitDate: inDays(days),
        time: time,
        reason: 'Contrôle',
        notes: notes,
        price: price,
      );

  DueItem appointment(int days, {String recordId = 'r1'}) =>
      dueItem('Contrôle', inDays(days), source: ReminderSource.vetVisit, recordId: recordId);

  group('what to ask', () {
    test('is one line each, without the marks of a list', () {
      expect(visit(1, notes: ' - Il boite ?\n\n• Son poids\n* Rage\nVenir à jeun ').questions, [
        'Il boite ?',
        'Son poids',
        'Rage',
        'Venir à jeun',
      ]);
      expect(visit(1, notes: '-5 kg en un mois').questions, ['-5 kg en un mois']);
      expect(visit(1).questions, isEmpty);
    });

    testWidgets('has its field until the appointment is over', (tester) async {
      final field = find.widgetWithText(LabeledField, 'À demander au véto (facultatif)');
      final notes = find.widgetWithText(LabeledField, 'Notes (facultatif)');
      Future<void> edit(int days) => open(
        tester,
        Scaffold(body: VetVisitForm(petId: 'p1', existing: visit(days, notes: 'Il boite ?'))),
        FakeRecords(),
      );

      await edit(2);
      expect(field, findsOneWidget);
      expect(notes, findsNothing);
      await edit(-1);
      expect(field, findsNothing);
      expect(notes, findsOneWidget);
      // The answers go with the questions.
      expect(find.text('Il boite ?'), findsOneWidget);
    });

    testWidgets('is on the home screen that day, first', (tester) async {
      final records = FakeRecords(
        vetVisits: [visit(0, notes: 'Il boite ?\nSon poids'), visit(2, id: 'r2', notes: 'Rage')],
      );
      reminders = [
        for (final late in ['Rage', 'Bravecto', 'Collier'])
          dueItem(late, inDays(-10), recordId: late),
        appointment(0),
        appointment(2, recordId: 'r2'),
      ];
      await open(tester, const HomeScreen(), records);

      expect(find.text('À demander au véto'), findsOneWidget);
      expect(find.text('Il boite ?'), findsOneWidget);
      expect(find.text('Son poids'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Contrôle')).dy,
        lessThan(tester.getTopLeft(find.text('Bravecto')).dy),
      );

      await tester.tap(find.text('Modifier'));
      await tester.pumpAndSettle();
      expect(find.byType(VetVisitForm), findsOneWidget);
    });

    testWidgets('waits for its day on the home screen', (tester) async {
      reminders = [appointment(2)];
      await open(tester, const HomeScreen(), FakeRecords(vetVisits: [visit(2, notes: 'Rage ?')]));
      expect(find.text('Contrôle'), findsOneWidget);
      expect(find.text('Rage ?'), findsNothing);
      expect(find.text('Modifier'), findsNothing);
      expect(find.text('Noter mes questions'), findsNothing);
    });

    testWidgets('can still be noted that day', (tester) async {
      reminders = [appointment(0)];
      final records = FakeRecords(vetVisits: [visit(0)]);
      await open(tester, const HomeScreen(), records);
      expect(find.text('À demander au véto'), findsNothing);

      await tester.tap(find.text('Noter mes questions'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.widgetWithText(LabeledField, 'À demander au véto (facultatif)'),
          matching: find.byType(TextField),
        ),
        'Il boite ?',
      );
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();
      expect(records.vetVisits.rows.single.notes, 'Il boite ?');
      expect(find.text('Il boite ?'), findsOneWidget);
    });

    testWidgets('can be read with the reminders and the appointments', (tester) async {
      final records = FakeRecords(
        vetVisits: [visit(2, notes: 'Il boite ?\nSon poids'), visit(-9, id: 'r0', notes: 'Repos')],
      );
      reminders = [appointment(2)];
      await open(tester, const RemindersScreen(), records);
      expect(find.text('Il boite ?'), findsOneWidget);

      await open(tester, const VetVisitsScreen(petId: 'p1'), records);
      expect(find.textContaining('À demander : Il boite ? · Son poids'), findsOneWidget);
      expect(find.textContaining('Repos'), findsOneWidget);
      expect(find.textContaining('À demander : Repos'), findsNothing);
    });
  });

  group('the day after', () {
    final card = find.text("Alors, qu'a dit le véto ?");

    testWidgets('asks what the vet said, until it is noted', (tester) async {
      final records = FakeRecords(vetVisits: [visit(-1, notes: 'Il boite ?')]);
      await open(tester, const HomeScreen(), records);
      expect(find.textContaining('Rex · Contrôle, hier.'), findsOneWidget);

      await tester.tap(card);
      await tester.pumpAndSettle();
      expect(find.byType(VetVisitForm), findsOneWidget);
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();
      // Even when there was nothing to add.
      expect(find.byType(VetVisitForm), findsNothing);
      expect(card, findsNothing);
      await open(tester, const HomeScreen(), records);
      expect(card, findsNothing);
    });

    testWidgets('can be told not to ask', (tester) async {
      final records = FakeRecords(vetVisits: [visit(-1), visit(-3, id: 'r0')]);
      await open(tester, const HomeScreen(), records);
      // The latest first.
      expect(find.textContaining('Contrôle, hier.'), findsOneWidget);
      await tester.tap(find.byTooltip('Ne plus proposer'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Contrôle, le '), findsOneWidget);
      await tester.tap(find.byTooltip('Ne plus proposer'));
      await tester.pumpAndSettle();
      expect(card, findsNothing);

      await open(tester, const HomeScreen(), records);
      expect(card, findsNothing);
    });

    testWidgets('has nothing to ask about a visit that says enough', (tester) async {
      Future<void> expectNothing(FakeRecords records) async {
        await open(tester, const HomeScreen(), records);
        expect(card, findsNothing);
      }

      await expectNothing(FakeRecords(vetVisits: [visit(-1, price: 0)]));
      await expectNothing(
        FakeRecords(
          vetVisits: [visit(-1)],
          documents: [
            PetDocument(
              id: 'd1',
              petId: 'p1',
              name: 'Ordonnance',
              path: 'p1/d1.jpg',
              mimeType: 'image/jpeg',
              createdAt: inDays(-1),
              record: (source: DocumentSource.vetVisit, id: 'r1'),
            ),
          ],
        ),
      );
      // Too long ago to remember.
      await expectNothing(FakeRecords(vetVisits: [visit(-7)]));
      await expectNothing(FakeRecords(vetVisits: [visit(1)]));
      pets = [
        Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: 'dog', diedOn: inDays(0)),
      ];
      await expectNothing(FakeRecords(vetVisits: [visit(-1)]));
    });

    testWidgets('comes an hour after its time', (tester) async {
      final records = FakeRecords(
        vetVisits: [visit(0, time: const TimeOfDay(hour: 9, minute: 0))],
      );
      await open(
        tester,
        const HomeScreen(),
        records,
        now: () => inDays(0).add(const Duration(hours: 9, minutes: 59)),
      );
      expect(card, findsNothing);
      await open(
        tester,
        const HomeScreen(),
        records,
        now: () => inDays(0).add(const Duration(hours: 10, minutes: 1)),
      );
      expect(find.textContaining("Rex · Contrôle, aujourd'hui."), findsOneWidget);
    });
  });
}
