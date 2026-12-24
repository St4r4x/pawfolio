import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/widgets/labeled_field.dart';

void main() {
  testWidgets('a screen reader hears the label on the field itself', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: LabeledField(label: 'Nom du vaccin', child: TextField()),
        ),
      ),
    );

    expect(
      tester.getSemantics(find.byType(EditableText)),
      isSemantics(label: 'Nom du vaccin', isTextField: true),
    );
    semantics.dispose();
  });
}
