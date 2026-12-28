import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pawfolio/documents.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/models/pet_document.dart';
import 'package:pawfolio/models/vet_visit.dart';
import 'package:pawfolio/providers/clock_provider.dart';
import 'package:pawfolio/providers/documents_provider.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/providers/picture_sharer_provider.dart';
import 'package:pawfolio/providers/reminders_provider.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/screens/album/album_photo_page.dart';
import 'package:pawfolio/screens/album/album_screen.dart';
import 'package:pawfolio/screens/album/album_thumbnail.dart';
import 'package:pawfolio/screens/records/documents_screen.dart';
import 'package:pawfolio/screens/year/year_picture.dart';
import 'package:pawfolio/screens/year/year_screen.dart';

import '../fake_records.dart';

PetDocument _photo(DateTime? takenOn, {String? caption}) => PetDocument(
  id: '$takenOn',
  petId: 'p1',
  name: takenOn == null ? 'Ordonnance' : PetDocument.nameOfPhoto(takenOn, caption: caption),
  path: 'u1/p1/$takenOn.jpg',
  mimeType: 'image/jpeg',
  createdAt: DateTime(2026, 12, 2),
  takenOn: takenOn,
);

final _jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0]);

PickedPhoto _picked(DateTime takenOn) =>
    (file: PickedDocument.check(PetDocument.nameOfPhoto(takenOn), _jpeg), takenOn: takenOn);

void main() {
  late FakeRecords records;
  late List<DocumentOrigin> asked;
  late List<PickedPhoto> picked;
  late List<(Uint8List, String)> shared;
  late DateTime now;

  setUp(() {
    records = FakeRecords();
    asked = [];
    picked = [];
    shared = [];
    now = DateTime(2026, 12, 24, 15);
  });

  Future<void> pumpScreen(WidgetTester tester, Widget screen) async {
    tester.view
      ..physicalSize = const Size(400, 1600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          ...records.overrides,
          upcomingRemindersProvider.overrideWith((ref) async => <DueItem>[]),
          clockProvider.overrideWithValue(() => now),
          petsProvider.overrideWith(
            (ref) async => [
              Pet(
                id: 'p1',
                ownerId: 'u1',
                name: 'Rex',
                species: 'dog',
                birthDate: DateTime(2021, 9, 14),
              ),
            ],
          ),
          albumPickerProvider.overrideWithValue((origin) async {
            asked.add(origin);
            return picked;
          }),
          pictureSharerProvider.overrideWithValue((png, name) async => shared.add((png, name))),
        ],
        child: MaterialApp.router(
          routerConfig: GoRouter(
            routes: [
              GoRoute(path: '/', builder: (_, _) => screen),
              GoRoute(
                path: '/pets/:id/annee',
                builder: (_, state) => YearScreen(
                  petId: state.pathParameters['id']!,
                  year: int.tryParse(state.uri.queryParameters['de'] ?? ''),
                ),
              ),
            ],
          ),
        ),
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

  Finder thumbnail(DateTime takenOn) => find.byWidgetPredicate(
    (widget) => widget is AlbumThumbnail && widget.photo.takenOn == takenOn,
  );

  group('the album', () {
    const screen = AlbumScreen(petId: 'p1');

    testWidgets('still empty, is pulled down to see what someone else has added', (tester) async {
      await pumpScreen(tester, screen);
      records.documents.rows.add(_photo(DateTime(2026, 12, 6)));
      // Well above the few words in the middle.
      await tester.flingFrom(const Offset(200, 150), const Offset(0, 500), 1200);
      await tester.pumpAndSettle();
      expect(find.text('Aucune photo'), findsNothing);
      expect(thumbnail(DateTime(2026, 12, 6)), findsOneWidget);
    });

    testWidgets('takes one photo, with its day and what to remember of it', (tester) async {
      picked = [_picked(DateTime(2026, 7, 14))];
      await pumpScreen(tester, screen);
      expect(find.text('Aucune photo'), findsOneWidget);

      await tapAndSettle(tester, find.text('Ajouter'));
      // Papers have their own page.
      expect(find.text('Choisir un PDF'), findsNothing);
      await tapAndSettle(tester, find.text('Prendre une photo'));
      expect(asked, [DocumentOrigin.camera]);
      expect(find.text('14 juillet 2026'), findsOneWidget);

      await tester.enterText(find.byType(TextField).last, '  À la mer ');
      await tapAndSettle(tester, find.text('Enregistrer'));

      final photo = records.documents.rows.single;
      expect((photo.name, photo.takenOn), ('À la mer', DateTime(2026, 7, 14)));
      expect(find.text('Juillet 2026  ·  4\u00A0ans'), findsOneWidget);
    });

    testWidgets('takes several at once, each on its own day', (tester) async {
      picked = [_picked(DateTime(2026, 7, 14)), _picked(DateTime(2026, 3, 2))];
      await pumpScreen(tester, screen);

      await tapAndSettle(tester, find.text('Ajouter'));
      await tapAndSettle(tester, find.text('Choisir des photos'));

      expect(find.text("2 photos ajoutées à l'album"), findsOneWidget);
      expect(records.documents.rows.map((photo) => photo.takenOn), [
        DateTime(2026, 7, 14),
        DateTime(2026, 3, 2),
      ]);
      // The first and the last one next to each other, then by month.
      expect(thumbnail(DateTime(2026, 3, 2)), findsNWidgets(2));
      expect(find.text('2 mars 2026'), findsOneWidget);
    });

    testWidgets('says when they could not be sent', (tester) async {
      picked = [_picked(DateTime(2026, 7, 14)), _picked(DateTime(2026, 3, 2))];
      records.documents.failure = const RejectedDocument('Ce fichier dépasse 10 Mo.');
      await pumpScreen(tester, screen);

      await tapAndSettle(tester, find.text('Ajouter'));
      await tapAndSettle(tester, find.text('Choisir des photos'));

      expect(find.textContaining('Ce fichier dépasse 10 Mo.'), findsOneWidget);
    });

    testWidgets('leaves the papers to their own page', (tester) async {
      final documents = [_photo(null), _photo(DateTime(2026, 7, 14), caption: 'À la mer')];
      records = FakeRecords(documents: documents);
      await pumpScreen(tester, screen);
      expect(find.byType(AlbumThumbnail), findsOneWidget);

      await pumpScreen(tester, const DocumentsScreen(petId: 'p1'));
      expect(find.text('Ordonnance'), findsOneWidget);
      expect(find.text('À la mer'), findsNothing);
    });
  });

  group('a photo on the whole screen', () {
    /// Photos can't be read in a test, and something turns until they are.
    Future<void> open(WidgetTester tester, PetDocument photo) async {
      await pumpScreen(tester, AlbumPhotoPage(photo));
    }

    final summer = _photo(DateTime(2026, 7, 14), caption: 'À la mer');
    final winter = _photo(DateTime(2026, 12, 20));

    testWidgets('tells about itself, and leads to the others', (tester) async {
      records = FakeRecords(documents: [summer, _photo(null), winter]);
      await open(tester, winter);
      expect(find.text('1 sur 2'), findsOneWidget);
      expect(find.text('20 décembre 2026 · 5\u00A0ans'), findsOneWidget);

      await tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
      await tester.pumpAndSettle();
      expect(find.text('2 sur 2'), findsOneWidget);
      expect(find.text('À la mer'), findsOneWidget);
      expect(find.text('14 juillet 2026 · 4\u00A0ans'), findsOneWidget);
    });

    testWidgets('is followed to its new place once its date is corrected', (tester) async {
      records = FakeRecords(documents: [winter, summer]);
      await open(tester, winter);

      await tapAndSettle(tester, find.byTooltip("Plus d'actions"));
      await tapAndSettle(tester, find.text('Modifier'));
      await tester.enterText(find.byType(TextField).last, 'Sa première neige');
      await tapAndSettle(tester, find.text('Enregistrer'));
      expect(find.text('Sa première neige'), findsOneWidget);

      // As if someone else had changed it.
      await records.documents.describe(
        records.documents.rows.first,
        takenOn: DateTime(2026, 2, 1),
        caption: 'Sa première neige',
      );
      ProviderScope.containerOf(
        tester.element(find.byType(AlbumPhotoPage)),
      ).invalidate(documentsProvider('p1'));
      await tester.pumpAndSettle();
      expect(find.text('2 sur 2'), findsOneWidget);
      expect(find.text('Sa première neige'), findsOneWidget);
    });

    testWidgets('makes way for the next one when it is deleted', (tester) async {
      records = FakeRecords(documents: [winter, summer]);
      await open(tester, winter);

      await tapAndSettle(tester, find.byTooltip("Plus d'actions"));
      await tapAndSettle(tester, find.text('Supprimer'));
      expect(find.text('Supprimer cette photo ?'), findsOneWidget);
      await tapAndSettle(tester, find.text('Supprimer').last);

      expect(records.documents.rows, [summer]);
      expect(find.text('1 sur 1'), findsOneWidget);
      expect(find.text('À la mer'), findsOneWidget);
    });
  });

  group('its year', () {
    const screen = YearScreen(petId: 'p1');
    final days = [for (var month = 2; month <= 12; month += 2) DateTime(2026, month, 1)];

    Future<void> share(WidgetTester tester) async {
      await tester.tap(find.text("Partager l'image"));
      await tester.pump();
      // Its drawing takes real time.
      for (var i = 0; i < 20 && shared.isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump();
      }
      await tester.pumpAndSettle();
    }

    List<DateTime?> shownDays(WidgetTester tester) => [
      for (final picture in tester.widget<YearPicture>(find.byType(YearPicture)).photos)
        picture.takenOn,
    ];

    testWidgets('becomes a picture to share, even without a photo', (tester) async {
      records = FakeRecords(
        vetVisits: [
          VetVisit(id: 'r1', petId: 'p1', visitDate: DateTime(2026, 5, 4), reason: 'Contrôle'),
        ],
      );
      await pumpScreen(tester, screen);
      expect(find.text('Rex en 2026'), findsOneWidget);
      expect(find.text('Ajoute des photos de 2026'), findsOneWidget);

      await share(tester);
      final (png, name) = shared.single;
      expect(name, 'Rex en 2026');
      final image = await tester.runAsync(() => decodeImageFromList(png));
      expect((image!.width, image.height), (1080, 1350));
    });

    testWidgets('shows four photos spread over it, or those that are chosen', (tester) async {
      records = FakeRecords(documents: [for (final day in days) _photo(day)]);
      await pumpScreen(tester, screen);
      expect(shownDays(tester), hasLength(YearPicture.mostPhotos));
      expect(shownDays(tester).first, days.first);
      expect(shownDays(tester).last, days.last);

      final left = days.where((day) => !shownDays(tester).contains(day)).first;
      await tapAndSettle(tester, thumbnail(left));
      expect(shownDays(tester), allOf(hasLength(YearPicture.mostPhotos), contains(left)));

      for (final day in shownDays(tester)) {
        await tapAndSettle(tester, thumbnail(day!));
      }
      // The last one stays.
      expect(shownDays(tester), hasLength(1));
    });

    testWidgets('is not shared with a hole in it', (tester) async {
      // They can't be read.
      records = FakeRecords(documents: [for (final day in days) _photo(day)]);
      await pumpScreen(tester, screen);

      await share(tester);
      expect(shared, isEmpty);
      expect(find.textContaining("Une photo ne s'est pas chargée."), findsOneWidget);
    });

    testWidgets('can be another one', (tester) async {
      records = FakeRecords(documents: [_photo(DateTime(2026, 5)), _photo(DateTime(2024, 5))]);
      await pumpScreen(tester, screen);
      await tapAndSettle(tester, find.text('2024'));

      expect(find.text('Rex en 2024'), findsOneWidget);
      expect(shownDays(tester), [DateTime(2024, 5)]);
    });

    testWidgets('is the one that just ended, from the album in January', (tester) async {
      now = DateTime(2027, 1, 10);
      records = FakeRecords(documents: [_photo(DateTime(2027, 1, 2)), _photo(DateTime(2026, 5))]);
      await pumpScreen(tester, const AlbumScreen(petId: 'p1'));
      await tapAndSettle(tester, find.text('Rex en 2026'));

      expect(shownDays(tester), [DateTime(2026, 5)]);
    });
  });
}
