import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/widgets/record_tile.dart';

void main() {
  testWidgets('a line that can be changed ends with nothing, but says so aloud', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              RecordTile(icon: Icons.vaccines, title: 'Rage', details: const [], onEdit: () {}),
              const RecordTile(icon: Icons.vaccines, title: 'Typhus', details: []),
            ],
          ),
        ),
      ),
    );
    SemanticsHintOverrides? hint(String title) => tester.getSemantics(find.text(title)).hintOverrides;
    expect(hint('Rage')?.onTapHint, 'modifier');
    expect(hint('Typhus')?.onTapHint, isNull);
    // The one before each.
    expect(find.byType(Icon), findsNWidgets(2));
    semantics.dispose();
  });
}
