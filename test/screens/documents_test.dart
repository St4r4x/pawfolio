import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/documents.dart';
import 'package:pawfolio/models/pet_document.dart';
import 'package:pawfolio/models/vaccination.dart';
import 'package:pawfolio/providers/documents_provider.dart';
import 'package:pawfolio/providers/link_opener_provider.dart';
import 'package:pawfolio/providers/offline_provider.dart';
import 'package:pawfolio/providers/reminders_provider.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/screens/records/documents_screen.dart';
import 'package:pawfolio/screens/records/vaccinations_screen.dart';
import 'package:pawfolio/widgets/document_image.dart';

import '../fake_records.dart';

PetDocument _document(
  String name, {
  String? path,
  String mimeType = 'application/pdf',
  DocumentRecord? record,
}) =>
    PetDocument(
      id: name,
      petId: 'p1',
      name: name,
      path: path ?? 'u1/p1/$name',
      mimeType: mimeType,
      createdAt: DateTime(2026, 12, 2),
      record: record,
    );

void main() {
  late FakeRecords records;
  late List<Uri> opened;
  late List<DocumentOrigin> asked;
  late List<String> shared;
  late List<PickedDocument> Function() picked;

  setUp(() {
    opened = [];
    asked = [];
    shared = [];
    picked = () => [PickedDocument.check('Ordonnance.pdf', utf8.encode('%PDF-1.4'))];
  });

  Future<void> pumpScreen(WidgetTester tester, Widget screen) async {
    tester.view
      ..physicalSize = const Size(400, 1400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...records.overrides,
          upcomingRemindersProvider.overrideWith((ref) async => <DueItem>[]),
          documentPickerProvider.overrideWithValue((origin) async {
            asked.add(origin);
            return picked();
          }),
          linkOpenerProvider.overrideWithValue((link) async => opened.add(link)),
          documentSharerProvider.overrideWithValue((document) async {
            if (records.documents.failure case final failure?) throw failure;
            shared.add(document.fileName);
          }),
        ],
        child: MaterialApp(home: screen),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  group("a pet's documents", () {
    const screen = DocumentsScreen(petId: 'p1');

    testWidgets('are added from the chosen place', (tester) async {
      records = FakeRecords();
      await pumpScreen(tester, screen);
      expect(find.text('Aucun document'), findsOneWidget);

      await tapAndSettle(tester, find.text('Ajouter'));
      await tapAndSettle(tester, find.text('Choisir un PDF'));

      expect(asked, [DocumentOrigin.pdf]);
      expect(records.documents.rows.single.record, isNull);
      expect(find.text('Ordonnance.pdf'), findsOneWidget);
      expect(find.text('Ajouté le 24 déc. 2026'), findsOneWidget);
    });

    testWidgets('say why a file is refused', (tester) async {
      records = FakeRecords();
      picked = () => [PickedDocument.check('notes.txt', Uint8List(3))];
      await pumpScreen(tester, screen);

      await tapAndSettle(tester, find.text('Ajouter'));
      await tapAndSettle(tester, find.text('Choisir des photos'));

      expect(find.text('Seuls les photos et les PDF sont acceptés.'), findsOneWidget);
      expect(records.documents.rows, isEmpty);
    });

    testWidgets('name the record they came with, as long as it exists', (tester) async {
      records = FakeRecords(
        vaccinations: [
          Vaccination(id: 'v1', petId: 'p1', name: 'Rage', dateAdministered: DateTime(2026)),
        ],
        documents: [
          _document('a.pdf', record: (source: DocumentSource.vaccination, id: 'v1')),
          _document('b.pdf', record: (source: DocumentSource.vaccination, id: 'gone')),
        ],
      );
      await pumpScreen(tester, screen);

      expect(find.text('Rage · 2 déc. 2026'), findsOneWidget);
      expect(find.text('Ajouté le 2 déc. 2026'), findsOneWidget);
    });

    testWidgets('are deleted only once confirmed', (tester) async {
      records = FakeRecords(documents: [_document('a.pdf')]);
      await pumpScreen(tester, screen);

      for (final answer in ['Annuler', 'Supprimer']) {
        expect(records.documents.rows, hasLength(1));
        await tapAndSettle(tester, find.byTooltip('Options de a.pdf'));
        await tapAndSettle(tester, find.text('Supprimer'));
        await tapAndSettle(tester, find.text(answer));
      }
      expect(records.documents.rows, isEmpty);
      expect(find.text('Aucun document'), findsOneWidget);
    });

    testWidgets('can be given a name that says more', (tester) async {
      records = FakeRecords(documents: [_document('scan_0012.pdf')]);
      await pumpScreen(tester, screen);

      await tapAndSettle(tester, find.byTooltip('Options de scan_0012.pdf'));
      await tapAndSettle(tester, find.text('Renommer'));
      await tester.enterText(find.byType(TextField), ' ');
      await tapAndSettle(tester, find.text('Enregistrer'));
      expect(find.text('Indique un nom.'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Prise de sang ');
      await tapAndSettle(tester, find.text('Enregistrer'));

      expect(records.documents.rows.single.name, 'Prise de sang');
      expect(find.text('Prise de sang'), findsOneWidget);
      expect(find.text('scan_0012.pdf'), findsNothing);
    });

    testWidgets('photos are shown in small, a PDF has an icon', (tester) async {
      records = FakeRecords(
        documents: [_document('Radio', mimeType: 'image/jpeg'), _document('Ordonnance.pdf')],
      );
      await pumpScreen(tester, screen);

      final preview = tester.widget<Image>(find.byType(Image)).image as ResizeImage;
      expect((preview.imageProvider as DocumentImage).path, 'u1/p1/Radio');
      expect(preview.width, 80);
      // Not a photo, in this test.
      expect(find.byIcon(Icons.image_outlined), findsOneWidget);
      expect(find.byIcon(Icons.picture_as_pdf_outlined), findsOneWidget);
    });

    testWidgets("open in the phone's reader, or in the app for a photo", (tester) async {
      records = FakeRecords(
        documents: [_document('a.pdf'), _document('b.jpg', mimeType: 'image/jpeg')],
      );
      await pumpScreen(tester, screen);

      await tapAndSettle(tester, find.text('a.pdf'));
      expect(opened, [Uri.parse('https://files.test/u1/p1/a.pdf')]);

      await tapAndSettle(tester, find.text('b.jpg'));
      expect(opened, hasLength(1));
      expect(find.byType(InteractiveViewer), findsOneWidget);
    });

    testWidgets('a PDF on the phone needs no connection', (tester) async {
      records = FakeRecords(documents: [_document('Ordonnance', path: 'u1/p1/1.pdf')]);
      records.documents.onPhone['u1/p1/1.pdf'] = Uint8List(3);
      final calls = <Object?>[];
      var hasReader = true;
      const channel = MethodChannel('pawfolio/documents');
      final messenger = tester.binding.defaultBinaryMessenger
        ..setMockMethodCallHandler(channel, (call) async {
          calls.add(call.arguments);
          return hasReader;
        });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await pumpScreen(tester, screen);

      await tapAndSettle(tester, find.text('Ordonnance'));
      expect(calls, [
        {'path': '/phone/u1/p1/1.pdf', 'type': 'application/pdf', 'name': 'Ordonnance.pdf'},
      ]);
      expect(opened, isEmpty);

      // Its browser may do.
      hasReader = false;
      await tapAndSettle(tester, find.text('Ordonnance'));
      expect(opened, [Uri.parse('https://files.test/u1/p1/1.pdf')]);
    });
  });

  testWidgets('a document is shared from its menu, and a photo from its page too', (tester) async {
    records = FakeRecords(
      documents: [
        _document('Ordonnance.pdf'),
        _document('Radio', path: 'u1/p1/123.jpg', mimeType: 'image/jpeg'),
      ],
    );
    await pumpScreen(tester, const DocumentsScreen(petId: 'p1'));

    await tapAndSettle(tester, find.byTooltip('Options de Ordonnance.pdf'));
    await tapAndSettle(tester, find.text('Partager'));
    expect(shared, ['Ordonnance.pdf']);

    await tapAndSettle(tester, find.text('Radio'));
    await tapAndSettle(tester, find.byTooltip('Partager'));
    expect(shared, ['Ordonnance.pdf', 'Radio.jpg']);

    records.documents.failure = Exception('storage');
    await tapAndSettle(tester, find.byTooltip('Partager'));
    expect(find.text('Une erreur est survenue, réessaie.'), findsWidgets);
  });

  group('the documents of a record', () {
    const screen = VaccinationsScreen(petId: 'p1');

    setUp(() => records = FakeRecords());

    Future<void> fillIn(WidgetTester tester) async {
      await pumpScreen(tester, screen);
      await tapAndSettle(tester, find.text('Ajouter'));
      await tester.enterText(find.byType(TextField).first, 'Rage');
      await tester.pumpAndSettle();
      await tapAndSettle(tester, find.text('Plus de détails'));
      await tapAndSettle(tester, find.text('Joindre une photo ou un PDF'));
      await tapAndSettle(tester, find.text('Choisir un PDF'));
      expect(find.text('Ordonnance.pdf'), findsOneWidget);
    }

    testWidgets('wait for a connection, unlike the rest', (tester) async {
      await fillIn(tester);
      final container = ProviderScope.containerOf(tester.element(find.byType(TextField).first));
      container.read(copyDateProvider.notifier).report(DateTime(2026, 12, 26));

      await tapAndSettle(tester, find.text('Enregistrer'));
      expect(find.textContaining('Hors ligne, les photos et documents'), findsOneWidget);
      expect(records.vaccinations.rows, isEmpty);

      await tapAndSettle(tester, find.byTooltip('Supprimer Ordonnance.pdf'));
      await tapAndSettle(tester, find.text('Enregistrer'));
      expect(records.vaccinations.rows, hasLength(1));
      expect(records.documents.rows, isEmpty);
    });

    testWidgets('are sent with a new one, and linked to it', (tester) async {
      await fillIn(tester);
      // Nothing leaves the phone before that.
      expect(records.documents.rows, isEmpty);

      await tapAndSettle(tester, find.text('Enregistrer'));

      final vaccination = records.vaccinations.rows.single;
      expect(
        records.documents.rows.single.record,
        (source: DocumentSource.vaccination, id: vaccination.id),
      );
      expect(find.textContaining('1 document'), findsOneWidget);
    });

    testWidgets('are not sent twice when saving had to be tried again', (tester) async {
      await fillIn(tester);
      records.vaccinations.failure = Exception('PGRST301');
      await tapAndSettle(tester, find.text('Enregistrer'));
      expect(find.text('Une erreur est survenue, réessaie.'), findsOneWidget);

      records.vaccinations.failure = null;
      await tapAndSettle(tester, find.text('Enregistrer'));

      expect(records.documents.rows, hasLength(1));
      expect(records.vaccinations.rows, hasLength(1));
    });

    testWidgets('keep the form open when they cannot be sent', (tester) async {
      await fillIn(tester);
      records.documents.failure = Exception('storage');
      await tapAndSettle(tester, find.text('Enregistrer'));

      expect(find.text('Une erreur est survenue, réessaie.'), findsOneWidget);
      expect(records.vaccinations.rows, isEmpty);
      expect(find.text('Ordonnance.pdf'), findsOneWidget);
    });

    testWidgets('are deleted when saving, not before', (tester) async {
      records = FakeRecords(
        vaccinations: [
          Vaccination(id: 'v1', petId: 'p1', name: 'Rage', dateAdministered: DateTime(2026)),
        ],
        documents: [_document('a.pdf', record: (source: DocumentSource.vaccination, id: 'v1'))],
      );
      await pumpScreen(tester, screen);
      await tapAndSettle(tester, find.text('Rage'));
      await tapAndSettle(tester, find.byTooltip('Supprimer a.pdf'));
      expect(find.text('a.pdf'), findsNothing);
      expect(records.documents.rows, hasLength(1));

      await tapAndSettle(tester, find.text('Enregistrer'));
      expect(records.documents.rows, isEmpty);
    });
  });
}
