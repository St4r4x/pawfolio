import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/providers/outbox_provider.dart';
import 'package:pawfolio/widgets/app_form_sheet.dart';
import 'package:pawfolio/widgets/labeled_field.dart';

void main() {
  /// Opens a form with six fields on a screen of [size].
  Future<void> openForm(WidgetTester tester, Size size) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showFormSheet(
                context,
                AppFormSheet(
                  title: 'Titre',
                  validate: () => null,
                  onSave: (_) async {},
                  fields: [
                    for (var i = 1; i <= 6; i++)
                      LabeledField(label: 'Champ $i', child: TextField(key: Key('$i'))),
                  ],
                ),
              ),
              child: const Text('Ouvrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Ouvrir'));
    await tester.pumpAndSettle();
  }

  final save = find.text('Enregistrer');

  testWidgets('on a phone held upright, the save button stays in view', (tester) async {
    await openForm(tester, const Size(390, 700));

    expect(save.hitTestable(), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const Key('6')),
      50,
      scrollable: find.byType(Scrollable).at(1),
    );
    expect(save.hitTestable(), findsOneWidget);
  });

  for (final (name, size) in [
    ('a small phone', const Size(360, 640)),
    ('a phone held sideways', const Size(844, 390)),
  ]) {
    testWidgets('on $name, the field being typed in stays in view above the keyboard', (
      tester,
    ) async {
      await openForm(tester, size);
      final field = find.byKey(const Key('2'));
      await tester.ensureVisible(field);
      await tester.pumpAndSettle();
      await tester.tap(field);
      await tester.pump();

      tester.view.viewInsets = const FakeViewPadding(bottom: 230);
      await tester.pumpAndSettle();

      final editable = find.descendant(of: field, matching: find.byType(EditableText));
      expect(tester.widget<EditableText>(editable).focusNode.hasFocus, isTrue);
      expect(field.hitTestable(), findsOneWidget);
      expect(tester.getRect(field).bottom, lessThanOrEqualTo(size.height - 230));
      tester.testTextInput.enterText('Rage');
      await tester.pump();
      expect(find.text('Rage'), findsOneWidget);

      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.text('Titre'), findsNothing);
    });
  }

  testWidgets('says that something waits for a connection, once kept on the phone', (tester) async {
    var waiting = 0;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showFormSheet(
                  context,
                  AppFormSheet(
                    title: 'Nouvelle pesée',
                    fields: const [],
                    validate: () => null,
                    onSave: (container) async =>
                        container.read(waitingProvider.notifier).report(waiting),
                  ),
                ),
                child: const Text('Ouvrir'),
              ),
            ),
          ),
        ),
      ),
    );
    Future<void> save() async {
      await tester.tap(find.text('Ouvrir'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();
      expect(find.text('Nouvelle pesée'), findsNothing);
    }

    final message = find.textContaining("C'est noté sur ce téléphone");
    await save();
    expect(message, findsNothing);
    waiting = 1;
    await save();
    expect(message, findsOneWidget);
  });
}
