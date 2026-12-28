import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/widgets/date_field.dart';

void main() {
  final from = DateTime(2026, 12, 24);

  Future<List<DateTime?>> pumpDueDate(
    WidgetTester tester,
    DateTime? dueDate, {
    DateTime? advised,
  }) async {
    final changes = <DateTime?>[];
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(
          body: DueDateField(
            from: from,
            dueDate: dueDate,
            onChanged: changes.add,
            advice: advised == null ? null : (date: advised, why: 'À son âge…'),
          ),
        ),
      ),
    );
    return changes;
  }

  String selected(WidgetTester tester) {
    final chip = tester
        .widgetList<ChoiceChip>(find.byType(ChoiceChip))
        .singleWhere((chip) => chip.selected);
    return (chip.label as Text).data!;
  }

  testWidgets('one tap sets a reminder at a usual interval, or removes it', (tester) async {
    final changes = await pumpDueDate(tester, null);
    expect(selected(tester), 'Aucun');
    expect(find.text('Pas de rappel'), findsOneWidget);

    for (final label in ['1 mois', '3 mois', '1 an', 'Aucun']) {
      await tester.tap(find.text(label));
    }

    expect(changes, [DateTime(2027, 1, 24), DateTime(2027, 3, 24), DateTime(2027, 12, 24), null]);
  });

  testWidgets('shows which interval a saved reminder matches', (tester) async {
    await pumpDueDate(tester, DateTime(2027, 12, 24));
    expect(selected(tester), '1 an');
    expect(find.text('Le 24 déc. 2027'), findsOneWidget);

    await pumpDueDate(tester, DateTime(2027, 5, 2));
    expect(selected(tester), 'Autre date');
    expect(find.text('Le 2 mai 2027'), findsOneWidget);
  });

  testWidgets('a better day than the usual intervals is offered first', (tester) async {
    final changes = await pumpDueDate(tester, null, advised: DateTime(2027, 1, 21));
    expect(find.text('À son âge…'), findsOneWidget);
    expect(selected(tester), 'Aucun');
    await tester.tap(find.text('Vers le 21 janv.'));
    expect(changes, [DateTime(2027, 1, 21)]);

    await pumpDueDate(tester, DateTime(2027, 1, 21), advised: DateTime(2027, 1, 21));
    expect(selected(tester), 'Vers le 21 janv.');
    // One chip for a day, whatever it is called.
    await pumpDueDate(tester, DateTime(2027, 1, 24), advised: DateTime(2027, 1, 24));
    expect(selected(tester), '1 mois');
    expect(find.textContaining('Vers le'), findsNothing);
  });

  testWidgets('any other date comes from a calendar in French', (tester) async {
    final changes = await pumpDueDate(tester, DateTime(2027, 5, 2));

    await tester.tap(find.text('Autre date'));
    await tester.pumpAndSettle();
    expect(find.text('Annuler'), findsOneWidget);
    // Weeks start on Monday: 3 May 2027 is one, so it sits left of the 4th.
    expect(tester.getCenter(find.text('3')).dx, lessThan(tester.getCenter(find.text('4')).dx));
    expect(tester.getCenter(find.text('3')).dx, lessThan(tester.getCenter(find.text('2')).dx));
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(changes, isEmpty);

    await tester.tap(find.text('Autre date'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('20'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(changes, [DateTime(2027, 5, 20)]);
  });

  test('a reminder in 1 year follows the date it counts from; a chosen date stays', () {
    final to = DateTime(2026, 12, 1);
    expect(shiftDueDate(DateTime(2027, 12, 24), from: from, to: to), DateTime(2027, 12, 1));
    expect(shiftDueDate(DateTime(2027, 5, 2), from: from, to: to), DateTime(2027, 5, 2));
    expect(shiftDueDate(null, from: from, to: to), isNull);
  });

  // Tests, like a phone in English, are set to 12 hours.
  testWidgets('the keyboard stays away once a date is chosen', (tester) async {
    DateTime? chosen;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              const TextField(),
              DateField(label: 'Départ', date: from, onChanged: (date) => chosen = date),
            ],
          ),
        ),
      ),
    );
    await tester.showKeyboard(find.byType(TextField));
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.tap(find.byIcon(Icons.calendar_today_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(chosen, from);
    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets('hours are typed on 24 hours, whatever the phone is set to', (tester) async {
    TimeOfDay? time = const TimeOfDay(hour: 18, minute: 0);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => TimeField(
              label: 'Heure',
              time: time,
              onChanged: (value) => setState(() => time = value),
            ),
          ),
        ),
      ),
    );

    for (final hour in [20, 9]) {
      await tester.tap(find.byType(InputDecorator));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.keyboard_outlined));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '$hour');
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      expect(time, TimeOfDay(hour: hour, minute: 0));
    }
  });
}
