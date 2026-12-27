import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/insights.dart';
import 'package:pawfolio/widgets/peek.dart';
import 'package:pawfolio/widgets/quick_action.dart';

void main() {
  late List<String> done;
  late Future<List<Insight>>? insights;

  setUp(() {
    done = [];
    insights = null;
  });

  Future<void> pump(
    WidgetTester tester, {
    Alignment alignment = Alignment.topCenter,
    int actions = 2,
    String? options,
    double height = 72,
  }) => tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: alignment,
          child: Peekable(
            options: options,
            peek: () => Peek(
              title: 'Rage',
              insights: insights,
              actions: [
                for (var i = 1; i <= actions; i++)
                  QuickAction(Icons.edit, 'Action $i', () => done.add('action $i')),
              ],
            ),
            child: SizedBox(
              height: height,
              child: ListTile(title: const Text('Vaccin'), onTap: () => done.add('ouvert')),
            ),
          ),
        ),
      ),
    ),
  );

  testWidgets('holding shows the menu, and the page stays as it is behind', (tester) async {
    await pump(tester);

    await tester.longPress(find.text('Vaccin'));
    await tester.pumpAndSettle();

    expect(find.text('Action 1'), findsOneWidget);
    // On the page, and lifted.
    expect(find.text('Vaccin'), findsNWidgets(2));
    expect(done, isEmpty);

    await tester.tap(find.text('Action 2'));
    await tester.pumpAndSettle();
    expect(done, ['action 2']);
    expect(find.text('Action 1'), findsNothing);
    expect(find.text('Vaccin'), findsOneWidget);
  });

  testWidgets('a tap still opens it, and one beside the menu only closes it', (tester) async {
    await pump(tester);

    await tester.tap(find.text('Vaccin'));
    await tester.pumpAndSettle();
    expect(done, ['ouvert']);

    await tester.longPress(find.text('Vaccin'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(10, 590));
    await tester.pumpAndSettle();
    expect(find.text('Action 1'), findsNothing);
    expect(done, ['ouvert']);
  });

  testWidgets('what there is to know comes once it is loaded, above the actions', (tester) async {
    final loading = Completer<List<Insight>>();
    insights = loading.future;
    await pump(tester);

    await tester.longPress(find.text('Vaccin'));
    await tester.pumpAndSettle();
    final before = tester.getTopLeft(find.text('Action 1')).dy;

    loading.complete([(label: 'Quand', value: 'il y a 8 mois')]);
    await tester.pumpAndSettle();
    expect(find.text('il y a 8 mois'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Action 1')).dy, greaterThan(before));
  });

  testWidgets('the menu is there even when nothing could be loaded', (tester) async {
    final loading = Completer<List<Insight>>();
    insights = loading.future;
    await pump(tester);

    await tester.longPress(find.text('Vaccin'));
    loading.completeError(StateError('offline'));
    await tester.pumpAndSettle();

    expect(find.text('Action 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('at the bottom of the screen, everything moves up', (tester) async {
    await pump(tester, alignment: Alignment.bottomCenter, actions: 5);

    await tester.longPress(find.text('Vaccin'));
    await tester.pumpAndSettle();

    expect(tester.getBottomLeft(find.text('Action 5')).dy, lessThan(600));
    final lifted = tester.getTopLeft(find.text('Vaccin').last).dy;
    expect(lifted, inInclusiveRange(0, tester.getTopLeft(find.text('Action 1')).dy));
  });

  testWidgets('a menu taller than the screen scrolls', (tester) async {
    await pump(tester, actions: 14, height: 400);

    await tester.longPress(find.text('Vaccin'));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(
      find.text('Action 14').hitTestable(),
      find.byType(SingleChildScrollView).last,
      const Offset(0, -100),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Action 14'));
    await tester.pumpAndSettle();

    expect(done, ['action 14']);
  });

  testWidgets('a screen reader has the menu too', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester);

    expect(
      tester.getSemantics(find.text('Vaccin')),
      isSemantics(label: 'Vaccin', hasTapAction: true, hasLongPressAction: true),
    );

    // For what it reads in several parts, the menu is something of its own.
    await pump(tester, options: 'Options de Rex');
    tester.semantics.tap(find.semantics.byLabel('Options de Rex'));
    await tester.pumpAndSettle();
    expect(find.text('Action 1'), findsOneWidget);
    semantics.dispose();
  });
}
