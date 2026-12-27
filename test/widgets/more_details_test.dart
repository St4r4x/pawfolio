import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/widgets/labeled_field.dart';
import 'package:pawfolio/widgets/more_details.dart';

void main() {
  const field = LabeledField(label: 'Prix', isOptional: true, child: TextField());

  Future<void> pump(WidgetTester tester, {required bool isOpen}) => tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: MoreDetails(summary: 'prix, notes', isOpen: isOpen, children: const [field]),
      ),
    ),
  );
  final shown = find.text('Prix').hitTestable();

  testWidgets('says what is in there, once, and shows it when asked to', (tester) async {
    await pump(tester, isOpen: false);
    expect(find.text('Facultatif : prix, notes'), findsOneWidget);
    expect(shown, findsNothing);

    await tester.tap(find.text('Plus de détails'));
    await tester.pumpAndSettle();
    expect(shown, findsOneWidget);
    expect(find.text('Prix (facultatif)'), findsNothing);
  });

  testWidgets('keeps what was typed when it is folded again', (tester) async {
    await pump(tester, isOpen: true);
    await tester.enterText(find.byType(TextField), '45');
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.text('Plus de détails'));
      await tester.pumpAndSettle();
    }
    expect(find.text('45').hitTestable(), findsOneWidget);
  });

  testWidgets('opens by itself once there is something to see', (tester) async {
    await pump(tester, isOpen: false);
    await pump(tester, isOpen: true);
    await tester.pumpAndSettle();
    expect(shown, findsOneWidget);

    await pump(tester, isOpen: false);
    await tester.pumpAndSettle();
    expect(shown, findsOneWidget);
  });

  testWidgets('comes up when it is tapped open, for what is in there to be seen', (tester) async {
    tester.view
      ..physicalSize = const Size(400, 600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Future<void> show({required bool isOpen}) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                const SizedBox(height: 520),
                MoreDetails(
                  summary: 'prix',
                  isOpen: isOpen,
                  children: const [field, SizedBox(height: 900)],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await show(isOpen: false);
    await tester.tap(find.text('Plus de détails'));
    // The form waits for it to be all there.
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(shown, findsOneWidget);
    expect(tester.getTopLeft(find.text('Plus de détails')).dy, lessThan(40));

    // By itself, it leaves the form where it is.
    await tester.pumpWidget(const SizedBox());
    await show(isOpen: false);
    await show(isOpen: true);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    expect(tester.getTopLeft(find.text('Plus de détails')).dy, greaterThan(500));
  });

  testWidgets('elsewhere, an optional field says so itself', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: field)));
    expect(find.text('Prix (facultatif)'), findsOneWidget);
  });
}
