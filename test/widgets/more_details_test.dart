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

  testWidgets('elsewhere, an optional field says so itself', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: field)));
    expect(find.text('Prix (facultatif)'), findsOneWidget);
  });
}
