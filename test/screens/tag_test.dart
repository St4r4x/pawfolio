import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/pet_tag.dart';
import 'package:pawfolio/providers/clock_provider.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/providers/tag_sharer_provider.dart';
import 'package:pawfolio/screens/tag/tag_screen.dart';

const _rex = Pet(
  id: 'rex',
  ownerId: 'u1',
  name: 'Rex',
  species: 'dog',
  care: (meals: null, habits: null, contact: 'Camille, 06 12 34 56 78'),
);

void main() {
  late List<({Uint8List content, String type, String name})> shared;
  Object? failure;

  setUp(() {
    shared = [];
    failure = null;
  });

  Future<void> open(WidgetTester tester, {List<Pet> pets = const [_rex], String id = 'rex'}) async {
    tester.view
      ..physicalSize = const Size(400, 1000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          petsProvider.overrideWith((ref) async => pets),
          clockProvider.overrideWithValue(() => DateTime(2026, 12, 24)),
          tagSharerProvider.overrideWithValue((content, type, name) async {
            if (failure case final failure?) throw failure;
            shared.add((content: content, type: type, name: name));
          }),
        ],
        child: MaterialApp(home: TagScreen(petId: id)),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Drawing a picture, or a page, takes real time.
  Future<void> share(WidgetTester tester, String button) async {
    await tester.runAsync(() async {
      await tester.tap(find.text(button));
      for (var tries = 0; tries < 60 && shared.isEmpty; tries++) {
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });
    await tester.pumpAndSettle();
  }

  const print = "L'imprimer à la bonne taille";
  const engrave = "Partager l'image, pour la faire graver";

  testWidgets('its image is the code, square by square', (tester) async {
    await open(tester);
    // In the field, and on the tag. The field also has it as an example.
    expect(find.text('06 12 34 56 78'), findsNWidgets(3));
    await share(tester, engrave);
    final (:content, :type, :name) = shared.single;
    expect((type, name), ('image/png', 'QR code de Rex.png'));

    final picture = img.decodePng(content)!;
    final code = TagCode('tel:+33612345678');
    final squares = code.side + 2 * quietSquares;
    expect((picture.width, picture.height), (squares * 32, squares * 32));
    final dark = {
      for (final (:row, :column, :length) in code.runs)
        for (var i = 0; i < length; i++) (row + quietSquares, column + i + quietSquares),
    };
    for (var row = 0; row < squares; row++) {
      for (var column = 0; column < squares; column++) {
        // Just inside two opposite corners: nothing spills over.
        for (final inside in [1, 30]) {
          final pixel = picture.getPixel(column * 32 + inside, row * 32 + inside);
          expect(pixel.r, dark.contains((row, column)) ? 0 : 255, reason: '$row, $column');
        }
      }
    }
  });

  testWidgets('its page to print is a PDF', (tester) async {
    await open(tester);
    await share(tester, print);
    final (:content, :type, :name) = shared.single;
    expect((type, name), ('application/pdf', 'Médaille de Rex.pdf'));
    expect(String.fromCharCodes(content.take(5)), '%PDF-');
  });

  testWidgets('needs a whole number', (tester) async {
    await open(tester, pets: [
      const Pet(id: 'mia', ownerId: 'u1', name: 'Mia', species: 'cat'),
    ], id: 'mia');
    await tester.tap(find.text(print));
    await tester.pump();
    expect(find.textContaining('Indique un numéro complet'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '+32 470 12 34 56');
    await tester.pump();
    expect(find.textContaining('Indique un numéro complet'), findsNothing);
    await share(tester, engrave);
    expect(shared, hasLength(1));
  });

  testWidgets('says so when it could not be shared', (tester) async {
    failure = Exception('no');
    await open(tester);
    await tester.runAsync(() async {
      await tester.tap(find.text(engrave));
      for (var tries = 0; tries < 60 && find.text('Un instant…').evaluate().isNotEmpty; tries++) {
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      await tester.pump();
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pumpAndSettle();
    expect(shared, isEmpty);
    expect(find.textContaining('Une erreur est survenue'), findsOneWidget);
    expect(find.text(print), findsOneWidget);
  });

  testWidgets('of a pet that is no longer there', (tester) async {
    await open(tester, id: 'gone');
    expect(find.text("Cet animal n'est plus là."), findsOneWidget);
  });
}
