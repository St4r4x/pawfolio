import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/doses.dart';
import 'package:pawfolio/formatting.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/models/treatment.dart';
import 'package:pawfolio/models/weight_entry.dart';
import 'package:pawfolio/notifications/notice_tap.dart';
import 'package:pawfolio/providers/current_user_id_provider.dart';
import 'package:pawfolio/providers/household_provider.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/providers/reminders_provider.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/screens/records/treatment_form.dart';
import 'package:pawfolio/screens/records/treatments_screen.dart';
import 'package:pawfolio/screens/reminders/reminders_screen.dart';

import '../due_item.dart';
import '../fake_household.dart';
import '../fake_records.dart';

const _morning = TimeOfDay(hour: 8, minute: 0);
const _evening = TimeOfDay(hour: 20, minute: 0);

/// Treatments given over several days, from the form to the last dose.
void main() {
  late FakeRecords records;
  late List<Pet> pets;
  late FakeHousehold household;

  /// The time it is for the reminders.
  late DateTime now;

  Treatment course({
    String id = 't1',
    String name = 'Amoxicilline',
    int from = -1,
    int? last = 5,
    DateTime? nextDueDate,
    String? amount,
    int? everyDays,
    List<int> weekdays = const [],
    double? stock,
    Map<GivenDose, DoseTick> given = const {},
  }) => Treatment(
    everyDays: everyDays,
    weekdays: weekdays,
    stock: stock,
    id: id,
    petId: 'p1',
    type: 'other',
    name: name,
    amount: amount,
    dateGiven: inDays(from),
    nextDueDate: nextDueDate,
    doseTimes: const [_morning, _evening],
    lastDay: last == null ? null : inDays(last),
    given: given,
  );

  setUp(() {
    records = FakeRecords();
    household = FakeHousehold();
    pets = const [Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: 'dog')];
    now = inDays(0).add(const Duration(hours: 9));
  });

  Future<void> pump(WidgetTester tester, Widget screen) async {
    tester.view
      ..physicalSize = const Size(390, 2200)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          petsProvider.overrideWith((ref) async => pets),
          currentUserIdProvider.overrideWith((ref) => Stream.value('u1')),
          householdRepositoryProvider.overrideWithValue(household),
          upcomingRemindersProvider.overrideWith(
            (ref) async => [
              for (final row in records.treatments.rows)
              ...[
                  ?DueItem.nextDose(row, petName: 'Rex', now: now),
                  ?DueItem.restock(row, petName: 'Rex', now: now),
                ],
            ],
          ),
          ...records.overrides,
        ],
        child: MaterialApp(
          home: screen,
          locale: const Locale('fr'),
          supportedLocales: const [Locale('fr')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  group('one that is over', () {
    Finder repeat(String name) => find.byWidgetPredicate(
      (widget) => widget is Text && widget.semanticsLabel == 'Refaire $name',
    );

    testWidgets('can be given again, with the same dose and for as long', (tester) async {
      records.treatments.rows.add(course(from: -40, last: -34, amount: '1 comprimé'));
      await pump(tester, const TreatmentsScreen(petId: 'p1'));
      await tester.tap(repeat('Amoxicilline'));
      await tester.pumpAndSettle();
      expect(find.text('Nouveau traitement'), findsOneWidget);
      await tap(tester, 'Enregistrer');

      final again = records.treatments.rows.last;
      expect((again.name, again.amount), ('Amoxicilline', '1 comprimé'));
      expect(DateUtils.dateOnly(again.dateGiven), inDays(0));
      expect(DateUtils.dateOnly(again.lastDay!), inDays(6));
      expect(again.doseTimes, const [_morning, _evening]);
      // Under way again: nothing is left to start over.
      expect(find.text('En cours'), findsOneWidget);
      expect(repeat('Amoxicilline'), findsNothing);
    });

    testWidgets('is only offered for the last time it was given, unless it is due', (
      tester,
    ) async {
      Treatment dewormer(String id, String name, int from, {int? due}) => Treatment(
        id: id,
        petId: 'p1',
        type: 'dewormer',
        name: name,
        dateGiven: inDays(from),
        nextDueDate: due == null ? null : inDays(due),
      );
      records.treatments.rows.addAll([
        dewormer('t1', 'Milbemax', -60, due: 30),
        dewormer('t2', 'milbemax', -150),
        dewormer('t3', 'Collier', -90, due: 2),
      ]);
      await pump(tester, const TreatmentsScreen(petId: 'p1'));
      expect(repeat('Milbemax'), findsOneWidget);
      expect(repeat('milbemax'), findsNothing);
      expect(repeat('Collier'), findsNothing);
    });
  });

  group('the form', () {
    Future<void> open(WidgetTester tester, {Treatment? existing, Treatment? renews}) => pump(
      tester,
      Scaffold(body: TreatmentForm(petId: 'p1', existing: existing, renews: renews)),
    );

    testWidgets('a week, morning and evening, in a few taps', (tester) async {
      await open(tester);
      expect(find.text('Prises par jour'), findsNothing);

      await tester.enterText(find.byType(TextField).first, 'Amoxicilline');
      await tap(tester, '7 jours');
      expect(find.text("Jusqu'au ${shortDate(inDays(6))} inclus"), findsOneWidget);
      expect(find.text('Rappel à 8 h et 20 h'), findsOneWidget);
      expect(find.text('Premier jour'), findsOneWidget);
      await tap(tester, 'Enregistrer');

      final saved = records.treatments.rows.single;
      expect(saved.doseTimes, const [_morning, _evening]);
      expect(DateUtils.dateOnly(saved.lastDay!), inDays(6));
      expect(saved.nextDueDate, isNull);
    });

    testWidgets('gives the same to the other pets of the species', (tester) async {
      pets = const [
        Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: 'dog'),
        Pet(id: 'p2', ownerId: 'u1', name: 'Nala', species: 'dog'),
        Pet(id: 'p3', ownerId: 'u1', name: 'Filou', species: 'dog'),
        Pet(id: 'p4', ownerId: 'u1', name: 'Mia', species: 'cat'),
      ];
      await open(tester);
      // What treats a dog can kill a cat.
      expect(find.text('Mia'), findsNothing);
      await tester.enterText(find.byType(TextField).first, 'Milbemax');
      await tap(tester, 'Nala');
      await tap(tester, 'Filou');
      await tap(tester, 'Filou');
      await tap(tester, 'Enregistrer');

      expect(records.treatments.rows.map((row) => (row.petId, row.name)), [
        ('p2', 'Milbemax'),
        ('p1', 'Milbemax'),
      ]);
      expect({for (final row in records.treatments.rows) row.id}, hasLength(2));
    });

    testWidgets('shows the weight of each pet, which the dose goes by', (tester) async {
      pets = const [
        Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: 'dog'),
        Pet(id: 'p2', ownerId: 'u1', name: 'Nala', species: 'dog'),
      ];
      await open(tester);
      expect(find.textContaining('La notice donne la dose'), findsNothing);
      records.weights.rows.addAll([
        WeightEntry(id: 'w1', petId: 'p1', weightKg: 32.4, recordedAt: inDays(-3)),
        WeightEntry(id: 'w2', petId: 'p2', weightKg: 12, recordedAt: inDays(-200)),
      ]);
      await tester.pumpWidget(const SizedBox());
      await open(tester);
      expect(
        find.textContaining('Rex : 32,4 kg le ${shortDate(inDays(-3))}. La notice'),
        findsOneWidget,
      );
      expect(find.textContaining('Nala : '), findsNothing);
      await tap(tester, 'Nala');
      expect(
        find.textContaining('Nala : 12 kg le ${shortDate(inDays(-200))}, à peser de nouveau'),
        findsOneWidget,
      );
    });

    testWidgets('is not for other pets any more once saved', (tester) async {
      pets = const [
        Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: 'dog'),
        Pet(id: 'p2', ownerId: 'u1', name: 'Nala', species: 'dog'),
      ];
      await open(tester, existing: course());
      expect(find.text('Aussi pour'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await open(tester, renews: course());
      expect(find.text('Aussi pour'), findsOneWidget);
    });

    testWidgets('says how much to give, wherever it has to be given', (tester) async {
      await open(tester);
      await tester.enterText(find.byType(TextField).first, 'Amoxicilline');
      await tester.enterText(find.widgetWithText(TextField, '1 comprimé, 2 ml…'), ' 1 comprimé ');
      await tap(tester, 'Antibiotique');
      await tap(tester, '7 jours');
      await tap(tester, 'Enregistrer');
      final saved = records.treatments.rows.single;
      expect((saved.amount, saved.type), ('1 comprimé', 'antibiotic'));

      // Saving closed the form's page: start from a new one.
      await tester.pumpWidget(const SizedBox());
      await pump(tester, const RemindersScreen());
      expect(find.text('Amoxicilline, 1\u00a0comprimé'), findsOneWidget);
      await pump(tester, const TreatmentsScreen(petId: 'p1'));
      expect(find.textContaining('1 comprimé · 2 fois par jour'), findsOneWidget);
    });

    testWidgets('is as much as the last time, until it is cleared', (tester) async {
      final last = course(amount: '1 comprimé');
      records.treatments.rows.add(last);
      await open(tester, renews: last);
      expect(find.text('1 comprimé'), findsOneWidget);

      await tester.enterText(find.widgetWithText(TextField, '1 comprimé'), ' ');
      await tap(tester, 'Enregistrer');
      expect(records.treatments.rows.map((row) => row.amount), unorderedEquals(['1 comprimé', null]));
    });

    testWidgets('the number of doses and their times can change', (tester) async {
      await open(tester);
      await tester.enterText(find.byType(TextField).first, 'Collyre');
      await tap(tester, '5 jours');
      await tap(tester, '3 fois');
      expect(find.text('Rappel à 8 h, 14 h et 20 h'), findsOneWidget);

      // Later than the last one: they stay in order.
      await tap(tester, '14 h');
      await tester.tap(find.byIcon(Icons.keyboard_outlined));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(find.byType(TextField).evaluate().length - 2), '22');
      await tap(tester, 'OK');
      expect(find.text('Rappel à 8 h, 20 h et 22 h'), findsOneWidget);

      await tap(tester, 'Enregistrer');
      expect(records.treatments.rows.single.doseTimes, const [
        _morning,
        _evening,
        TimeOfDay(hour: 22, minute: 0),
      ]);
    });

    testWidgets('without an end, there is nothing to start over', (tester) async {
      records.treatments.rows.add(course());
      await open(tester, existing: course(nextDueDate: inDays(90)));
      expect(find.text('À refaire'), findsOneWidget);
      await tap(tester, 'Non');
      expect(find.text('Pas de rappel'), findsNothing, reason: 'there is one for each dose');
      await tap(tester, 'Sans fin');
      expect(find.text('À refaire'), findsNothing);
      await tap(tester, 'Enregistrer');

      final saved = records.treatments.rows.single;
      expect((saved.lastDay, saved.nextDueDate), (null, null));
      expect(saved.doseTimes, const [_morning, _evening]);
    });

    testWidgets('back to a single day, nothing of it is left', (tester) async {
      records.treatments.rows.add(course());
      await open(tester, existing: course());
      await tap(tester, 'Une fois');
      await tap(tester, 'Enregistrer');

      final saved = records.treatments.rows.single;
      expect(saved.doseTimes, isEmpty);
      expect(saved.lastDay, isNull);
    });

    testWidgets('done again, it is as long as the last time', (tester) async {
      final last = course(from: -90, last: -86, nextDueDate: inDays(0));
      await open(tester, renews: last);
      expect(find.text("Jusqu'au ${shortDate(inDays(4))} inclus"), findsOneWidget);
      await tap(tester, 'Enregistrer');

      final saved = records.treatments.rows.single;
      expect(DateUtils.dateOnly(saved.lastDay!), inDays(4));
      expect(saved.doseTimes, const [_morning, _evening]);
    });

    testWidgets('two doses at the same time are one too many', (tester) async {
      final twice = Treatment(
        id: 't1',
        petId: 'p1',
        type: 'other',
        name: 'Amoxicilline',
        dateGiven: inDays(0),
        doseTimes: const [_morning, _morning],
      );
      records.treatments.rows.add(twice);
      await open(tester, existing: twice);
      await tap(tester, 'Enregistrer');
      expect(find.text('Deux prises sont à la même heure.'), findsOneWidget);
    });
  });

  group('the days', () {
    Future<void> open(WidgetTester tester, {Treatment? existing}) =>
        pump(tester, Scaffold(body: TreatmentForm(petId: 'p1', existing: existing)));
    String days(Iterable<int> from) => listLabel([
      for (final day in from) shortWeekdayDate(inDays(day)),
    ]);

    testWidgets('one out of two, from the first', (tester) async {
      await open(tester);
      expect(find.text('Jours'), findsNothing, reason: 'it is given once');
      await tester.enterText(find.byType(TextField).first, 'Cortisone');
      await tap(tester, '10 jours');
      await tap(tester, 'Un jour sur deux');
      expect(find.text(capitalized('${days([0, 2, 4])}…')), findsOneWidget);
      await tap(tester, 'Enregistrer');

      final saved = records.treatments.rows.single;
      expect(saved.everyDays, 2);
      expect(saved.weekdays, isEmpty);
      expect(saved.rhythmLabel, '2 fois, un jour sur deux');
    });

    testWidgets('some of the week, one at least, and seven are all of them', (tester) async {
      await open(tester);
      await tester.enterText(find.byType(TextField).first, 'Cortisone');
      await tap(tester, 'Sans fin');
      await tap(tester, 'Certains jours');
      final today = DateTime.now().weekday;
      String chip(int weekday) => '${weekdayNames[(weekday - 1) % 7].substring(0, 3)}.';
      // The first day is one of them, until others are.
      await tap(tester, chip(today));
      await tap(tester, chip(today + 1));
      await tap(tester, chip(today));
      await tap(tester, 'Enregistrer');
      expect(records.treatments.rows.single.weekdays, [today % 7 + 1]);

      await tester.pumpWidget(const SizedBox());
      await open(tester);
      await tester.enterText(find.byType(TextField).first, 'Cortisone');
      await tap(tester, 'Sans fin');
      await tap(tester, 'Certains jours');
      for (var i = 1; i < 7; i++) {
        await tap(tester, chip(today + i));
      }
      await tap(tester, 'Enregistrer');
      expect(records.treatments.rows.last.weekdays, isEmpty);
    });

    testWidgets('must be some before the last', (tester) async {
      final late = course(from: 0, last: 1, weekdays: [inDays(4).weekday]);
      records.treatments.rows.add(late);
      await open(tester, existing: late);
      await tap(tester, 'Enregistrer');
      expect(
        find.text('Aucun des jours choisis ne tombe pendant le traitement.'),
        findsOneWidget,
      );
    });

    testWidgets('without any today, the page says when the next one is', (tester) async {
      records.treatments.rows.add(
        course(
          from: -1,
          everyDays: 2,
          // Yesterday evening's could still be given during the night.
          given: {
            for (final number in [0, 1]) (day: inDays(-1), number: number): (by: null, at: null, sitter: null),
          },
        ),
      );
      await pump(tester, const TreatmentsScreen(petId: 'p1'));
      expect(find.text("Donné aujourd'hui"), findsNothing);
      expect(find.text('Prochaine prise : ${weekdayDate(inDays(1))} à 8 h'), findsOneWidget);
    });
  });

  testWidgets('a code scanned from the name shows where it went', (tester) async {
    await pump(tester, const Scaffold(body: TreatmentForm(petId: 'p1')));
    await tester.enterText(find.byType(TextField).first, 'Milbemax');
    await tester.tap(find.byTooltip('Scanner un code-barres'));
    await tester.pump();
    tester.state<NavigatorState>(find.byType(Navigator)).pop('3411112');
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, '3411112').hitTestable(), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Milbemax'), findsOneWidget);
  });

  group('what is left', () {
    testWidgets('is typed in the unit of the dose, and only written when it changes', (
      tester,
    ) async {
      await pump(tester, const Scaffold(body: TreatmentForm(petId: 'p1')));
      await tester.enterText(find.byType(TextField).first, 'Apoquel');
      await tap(tester, 'Plus de détails');
      expect(find.text('Il en reste'), findsNothing);
      await tap(tester, 'Sans fin');
      await tester.enterText(find.widgetWithText(TextField, '1 comprimé, 2 ml…'), '½ comprimé');
      // It is counted in what the dose says.
      await tester.pump();
      final stock = find.widgetWithText(TextField, 'comprimés');
      await tester.enterText(stock, 'douze');
      await tap(tester, 'Enregistrer');
      expect(find.text("Vérifie ce qu'il en reste, par exemple 12."), findsOneWidget);
      await tester.enterText(stock, '12');
      await tester.pumpAndSettle();
      expect(find.text('0,5 comprimé de moins à chaque prise cochée'), findsOneWidget);
      await tap(tester, 'Enregistrer');
      final saved = records.treatments.rows.single;
      expect((saved.stock, saved.stockPerDose), (12, 0.5));

      await tester.pumpWidget(const SizedBox());
      await pump(tester, Scaffold(body: TreatmentForm(petId: 'p1', existing: saved)));
      await tap(tester, 'Enregistrer');
      expect(records.treatments.counted, isEmpty);
      await tester.pumpWidget(const SizedBox());
      await pump(tester, Scaffold(body: TreatmentForm(petId: 'p1', existing: saved)));
      await tester.enterText(find.widgetWithText(TextField, '12'), '');
      await tap(tester, 'Enregistrer');
      expect(records.treatments.counted, [saved.id]);
      expect(records.treatments.rows.single.stock, isNull);
    });

    testWidgets('goes down with each dose, up with what is bought', (tester) async {
      records.treatments.rows.add(course(stock: 9, amount: '1 comprimé', last: null));
      await pump(tester, const TreatmentsScreen(petId: 'p1'));
      expect(find.textContaining('Il reste 9 comprimés · pour '), findsOneWidget);
      await tap(tester, '8 h');
      expect(find.textContaining('Il reste 8 comprimés'), findsOneWidget);

      await tap(tester, "J'en ai racheté");
      await tap(tester, 'Enregistrer');
      expect(find.text('Indique combien tu en as racheté, par exemple 30.'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '80');
      await tester.pumpAndSettle();
      expect(find.text('Ça fera 88 comprimés en tout'), findsOneWidget);
      await tap(tester, 'Enregistrer');
      // Enough for more than a month: nothing else to say.
      expect(find.text('Il reste 88 comprimés'), findsOneWidget);
    });

    testWidgets('has a reminder once it runs out, which nothing can postpone', (tester) async {
      records.treatments.rows.add(course(stock: 9, amount: '1 comprimé', last: null));
      await pump(tester, const RemindersScreen());
      final tile = find.ancestor(
        of: find.text('Amoxicilline à racheter'),
        matching: find.byType(Column),
      );
      expect(tile, findsWidgets);
      expect(find.textContaining('il en reste pour 4 jours'), findsOneWidget);
      await tester.tap(find.text('Amoxicilline à racheter'));
      await tester.pumpAndSettle();
      expect(find.text('Reporter'), findsNothing);
      await tester.tap(find.text('Racheté').last);
      await tester.pumpAndSettle();
      expect(find.text('Amoxicilline racheté'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '100');
      await tap(tester, 'Enregistrer');
      expect(find.text('Stock noté pour Rex.'), findsOneWidget);
      expect(find.text('Amoxicilline à racheter'), findsNothing);
    });
  });

  group('the page', () {
    testWidgets('sets apart what is under way, and ticks today\'s doses', (tester) async {
      records.treatments.rows.addAll([
        course(),
        course(id: 't2', name: 'Panacur', from: -90, last: -86),
        Treatment(
          id: 't3',
          petId: 'p1',
          type: 'dewormer',
          name: 'Milbemax',
          dateGiven: inDays(-30),
        ),
      ]);
      await pump(tester, const TreatmentsScreen(petId: 'p1'));

      double y(String text) => tester.getTopLeft(find.text(text)).dy;
      expect(
        [y('En cours'), y('Amoxicilline'), y('Historique'), y('Panacur'), y('Milbemax')],
        [...[y('En cours'), y('Amoxicilline'), y('Historique'), y('Panacur'), y('Milbemax')]]
          ..sort(),
      );
      expect(find.textContaining('2 fois par jour · du '), findsOneWidget);
      expect(find.textContaining('jour 2 sur 7'), findsOneWidget);
      // The next dose is right there: no need for a reminder above it.
      expect(find.text('À faire'), findsNothing);

      bool ticked(String time) =>
          tester.widget<FilterChip>(find.widgetWithText(FilterChip, time)).selected;
      expect((ticked('8 h'), ticked('20 h')), (false, false));

      await tap(tester, '20 h');
      expect((ticked('8 h'), ticked('20 h')), (false, true));
      expect(records.treatments.rows.first.given.keys, {(day: inDays(0), number: 1)});

      await tap(tester, '20 h');
      expect((ticked('8 h'), ticked('20 h')), (false, false));
    });

    testWidgets('says who gave each dose, in a household', (tester) async {
      final given = {
        (day: inDays(0), number: 0): (
          by: 'u2',
          at: inDays(0).add(const Duration(hours: 8, minutes: 12)),
          sitter: null,
        ),
      };
      records.treatments.rows.add(course(given: given));
      await pump(tester, const TreatmentsScreen(petId: 'p1'));
      expect(find.textContaining('noté'), findsNothing, reason: 'there is nobody else');

      household.people = [(userId: 'u1', firstName: 'Camille'), (userId: 'u2', firstName: 'Alix')];
      await tester.pumpWidget(const SizedBox());
      await pump(tester, const TreatmentsScreen(petId: 'p1'));
      expect(find.text('8 h : noté par Alix à 8 h 12'), findsOneWidget);

      await tap(tester, '20 h');
      expect(find.textContaining('20 h : noté par toi à '), findsOneWidget);
    });

    testWidgets('says that whoever looks after it gave a dose, even to someone alone', (
      tester,
    ) async {
      records.treatments.rows.add(
        course(
          given: {
            (day: inDays(0), number: 0): (
              by: null,
              at: inDays(0).add(const Duration(hours: 8, minutes: 12)),
              sitter: 'Léa',
            ),
          },
        ),
      );
      await pump(tester, const TreatmentsScreen(petId: 'p1'));
      expect(find.text('8 h : noté par Léa à 8 h 12'), findsOneWidget);
    });

    testWidgets('says so when someone just gave it', (tester) async {
      household.people = [(userId: 'u1', firstName: 'Camille'), (userId: 'u2', firstName: 'Alix')];
      records.treatments
        ..rows.add(course())
        ..tickedBefore = (
          by: 'u2',
          at: inDays(0).add(const Duration(hours: 8, minutes: 12)),
          sitter: null,
        );
      await pump(tester, const TreatmentsScreen(petId: 'p1'));
      await tap(tester, '8 h');
      expect(
        find.text('Amoxicilline : déjà noté par Alix à 8 h 12.'),
        findsOneWidget,
      );
      expect(tester.widget<FilterChip>(find.widgetWithText(FilterChip, '8 h')).selected, isTrue);
    });

    testWidgets('says so when a dose could not be noted', (tester) async {
      records.treatments.rows.add(course());
      await pump(tester, const TreatmentsScreen(petId: 'p1'));
      records.treatments.failure = Exception('boom');

      await tap(tester, '8 h');
      expect(find.byType(SnackBar), findsOneWidget);
      expect(tester.widget<FilterChip>(find.widgetWithText(FilterChip, '8 h')).selected, isFalse);
    });

    testWidgets('one that has not started has nothing to tick', (tester) async {
      records.treatments.rows.add(course(from: 1));
      await pump(tester, const TreatmentsScreen(petId: 'p1'));
      expect(find.textContaining('commence demain'), findsOneWidget);
      expect(find.byType(FilterChip), findsNothing);
    });
  });

  group('the reminder', () {
    testWidgets('takes one tap, and can be taken back', (tester) async {
      records.treatments.rows.add(course());
      await pump(tester, const RemindersScreen());
      expect(find.text("Rex · à 8\u00a0h"), findsOneWidget);
      // Nothing to put off: the next one comes anyway.
      await tester.tap(find.textContaining('Amoxicilline'));
      await tester.pumpAndSettle();
      expect(find.text('Modifier le traitement'), findsOneWidget);
      expect(find.text('Reporter'), findsNothing);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      await tap(tester, 'Donné');
      expect(records.treatments.rows.single.given.keys, {(day: inDays(0), number: 0)});
      expect(find.text("Amoxicilline : c'est noté pour Rex."), findsOneWidget);
      // It is 9 o'clock: too early for this evening's.
      expect(find.text("Rex · à 20\u00a0h"), findsOneWidget);
      expect(find.text('Donné'), findsNothing);

      await tap(tester, 'Annuler');
      expect(records.treatments.rows.single.given, isEmpty);
      expect(find.text("Rex · à 8\u00a0h"), findsOneWidget);
    });

    testWidgets('says who gave it first, with nothing to take back', (tester) async {
      records.treatments
        ..rows.add(course())
        ..tickedBefore = (
          by: 'u2',
          at: inDays(0).add(const Duration(hours: 8, minutes: 12)),
          sitter: null,
        );
      await pump(tester, const RemindersScreen());
      household.people = [(userId: 'u1', firstName: 'Camille'), (userId: 'u2', firstName: 'Alix')];

      await tap(tester, 'Donné');
      expect(
        find.text('Amoxicilline : déjà noté par Alix à 8 h 12.'),
        findsOneWidget,
      );
      expect(find.text('Annuler'), findsNothing);
      expect(find.text("Rex · à 20\u00a0h"), findsOneWidget);
    });

    testWidgets('of last night is late until this morning\'s', (tester) async {
      now = inDays(0).add(const Duration(hours: 1));
      records.treatments.rows.add(course());
      await pump(tester, const RemindersScreen());
      expect(find.text('En retard'), findsOneWidget);
      expect(find.text('Rex · hier à 20\u00a0h'), findsOneWidget);
      expect(find.text('Donné'), findsOneWidget);
    });

    testWidgets('is ticked from its notification, but not the one after it', (tester) async {
      records.treatments.rows.add(course());
      await pump(tester, const RemindersScreen());
      Future<void> tapNotice() async {
        ProviderScope.containerOf(tester.element(find.byType(RemindersScreen)))
            .read(noticeTapProvider.notifier)
            .set(
              NoticeTap(NoticeAction.done, [
                (
                  source: ReminderSource.treatment,
                  recordId: 't1',
                  dose: (day: inDays(0), number: 0),
                  due: null,
                ),
              ]),
            );
        await tester.pumpAndSettle();
      }

      await tapNotice();
      expect(records.treatments.rows.single.given.keys, {(day: inDays(0), number: 0)});
      expect(find.text("Amoxicilline : c'est noté pour Rex."), findsOneWidget);

      // By then the reminder is about this evening's.
      await tapNotice();
      expect(records.treatments.rows.single.given, hasLength(1));
    });

    testWidgets('is ticked with those due at the same time, and so is it taken back', (
      tester,
    ) async {
      records.treatments.rows.addAll([course(), course(id: 't2', name: 'Cardalis')]);
      await pump(tester, const RemindersScreen());
      ProviderScope.containerOf(tester.element(find.byType(RemindersScreen)))
          .read(noticeTapProvider.notifier)
          .set(
            NoticeTap(NoticeAction.done, [
              for (final id in ['t1', 't2'])
                (
                  source: ReminderSource.treatment,
                  recordId: id,
                  dose: (day: inDays(0), number: 0),
                  due: null,
                ),
            ]),
          );
      await tester.pumpAndSettle();
      expect([for (final row in records.treatments.rows) row.given.length], [1, 1]);
      expect(find.text("Amoxicilline et Cardalis : c'est noté pour Rex."), findsOneWidget);

      await tap(tester, 'Annuler');
      expect([for (final row in records.treatments.rows) row.given.length], [0, 0]);
    });

    testWidgets('stays when it could not be noted', (tester) async {
      records.treatments.rows.add(course());
      await pump(tester, const RemindersScreen());
      records.treatments.failure = Exception('boom');

      await tap(tester, 'Donné');
      expect(find.text("Rex · à 8\u00a0h"), findsOneWidget);
      expect(find.text("Amoxicilline : c'est noté pour Rex."), findsNothing);
      expect(find.byType(SnackBar), findsOneWidget);
    });
  });
}
