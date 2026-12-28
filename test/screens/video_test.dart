import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/models/journal_entry.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/models/pet_document.dart';
import 'package:pawfolio/providers/documents_provider.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/providers/videos_provider.dart';
import 'package:pawfolio/screens/records/journal_screen.dart';
import 'package:pawfolio/widgets/video_stage.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import '../fake_records.dart';
import '../fake_videos.dart';

const _rex = Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: 'dog');

final _limp = JournalEntry(
  id: 'j1',
  petId: 'p1',
  date: DateTime(2026, 12, 20),
  symptom: Symptom.limping,
);

final _video = PetDocument(
  id: 'd1',
  petId: 'p1',
  name: 'Vidéo du 20 déc. 2026',
  path: 'u1/p1/d1.mp4',
  mimeType: 'video/mp4',
  createdAt: DateTime(2026, 12, 20),
  record: (source: DocumentSource.journal, id: 'j1'),
);

void main() {
  test('a time is told to the nearest second', () {
    expect(videoTime(const Duration(milliseconds: 29994)), '0:30');
    expect(videoTime(const Duration(minutes: 1, seconds: 12)), '1:12');
  });

  late FakeRecords records;
  late FakeVideos phone;
  late FakePlayer player;
  late List<DocumentOrigin> asked;
  late List<PetDocument> shared;

  /// What the user films or chooses. Null when they change their mind.
  String? chosen;

  setUp(() {
    records = FakeRecords(journal: [_limp]);
    phone = FakeVideos()
      ..lengths['/cache/court.mp4'] = const Duration(seconds: 12)
      ..lengths['/cache/long.mp4'] = const Duration(seconds: 72);
    VideoPlayerPlatform.instance = player = FakePlayer();
    asked = [];
    shared = [];
    chosen = '/cache/court.mp4';
  });

  Future<void> open(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(400, 1400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          ...records.overrides,
          petsProvider.overrideWith((ref) async => [_rex]),
          videoToolsProvider.overrideWithValue(phone),
          videoPickerProvider.overrideWithValue((origin) async {
            asked.add(origin);
            return chosen;
          }),
          documentSharerProvider.overrideWithValue((document) async => shared.add(document)),
        ],
        child: const MaterialApp(home: JournalScreen(petId: 'p1')),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> add(WidgetTester tester, String origin) async {
    await tap(tester, find.text('Ajouter une photo ou une vidéo'));
    await tap(tester, find.text(origin));
  }

  Slider slider(WidgetTester tester) => tester.widget(find.byType(Slider));

  group('in the journal', () {
    testWidgets('a limp is filmed, then noted with it', (tester) async {
      records = FakeRecords();
      await open(tester);
      await tap(tester, find.text('Ajouter'));
      expect(find.textContaining('Filme-le'), findsNothing);
      await tap(tester, find.text('Boiterie'));
      expect(find.textContaining('Filme-le de côté'), findsOneWidget);

      await add(tester, 'Filmer');
      expect(asked, [DocumentOrigin.film]);
      expect(find.textContaining('Vidéo du '), findsOneWidget);
      await tap(tester, find.text('Enregistrer'));

      final document = records.documents.rows.single;
      expect(document.mimeType, 'video/mp4');
      expect(document.record!.id, records.journal.rows.single.id);
      expect(phone.shrunk, [('/cache/court.mp4', Duration.zero)]);
      expect(phone.forgotten, ['/cache/court.mp4']);
      expect(find.bySemanticsLabel('Ouvrir ${document.name}'), findsOneWidget);
    });

    testWidgets('a form saved too early waits for its video', (tester) async {
      phone.shrinking = Completer();
      await open(tester);
      await tap(tester, find.text('Boiterie'));
      await tap(tester, find.text('Ajouter une photo ou une vidéo'));
      await tester.tap(find.text('Choisir une vidéo'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Préparation de la vidéo…'), findsOneWidget);
      expect(find.text('42\u00A0%'), findsOneWidget);

      await tester.tap(find.text('Enregistrer'));
      await tester.pump(const Duration(seconds: 1));
      expect(records.documents.rows, isEmpty);

      phone.shrinking!.complete();
      await tester.pumpAndSettle();
      expect(records.documents.rows, hasLength(1));
      expect(find.text('Enregistrer'), findsNothing);
    });

    testWidgets('one that cannot be read is refused, and the rest is kept', (tester) async {
      chosen = '/cache/autre.mov';
      await open(tester);
      await tap(tester, find.text('Boiterie'));
      await add(tester, 'Choisir une vidéo');
      expect(find.text('Cette vidéo ne peut pas être lue ici.'), findsOneWidget);
      expect(phone.forgotten, ['/cache/autre.mov']);

      chosen = null;
      await add(tester, 'Filmer');
      expect(find.text('Cette vidéo ne peut pas être lue ici.'), findsNothing);
      await tap(tester, find.text('Enregistrer'));
      expect(find.text('Enregistrer'), findsNothing);
      expect(records.documents.rows, isEmpty);
    });

    testWidgets('a photo or a PDF can still be added', (tester) async {
      await open(tester);
      await tap(tester, find.text('Boiterie'));
      await tap(tester, find.text('Ajouter une photo ou une vidéo'));
      for (final origin in ['Prendre une photo', 'Filmer', 'Choisir des photos', 'Choisir un PDF']) {
        expect(find.text(origin), findsOneWidget);
      }
    });
  });

  group('a video that is too long', () {
    setUp(() {
      chosen = '/cache/long.mp4';
      VideoPlayerPlatform.instance = player = FakePlayer(length: const Duration(seconds: 72));
    });

    testWidgets('is cut where the user says', (tester) async {
      await open(tester);
      await tap(tester, find.text('Boiterie'));
      await add(tester, 'Choisir une vidéo');
      expect(find.textContaining('Ta vidéo dure 1:12'), findsOneWidget);
      expect(find.text('De 0:00 à 0:30'), findsOneWidget);
      expect(slider(tester).max, 42000);

      slider(tester).onChanged!(25000);
      await tester.pumpAndSettle();
      expect(find.text('De 0:25 à 0:55'), findsOneWidget);
      expect(player.done.last, 'seek 25');

      await tester.tap(find.bySemanticsLabel('Lire la vidéo'));
      await tester.pump();
      expect(player.done, contains('play'));
      // It stops at the end of the passage, and goes back to its start.
      player.position = const Duration(seconds: 56);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(player.done.sublist(player.done.length - 2), containsAll(['pause', 'seek 25']));

      await tap(tester, find.text('Garder ce passage'));
      expect(phone.shrunk, [('/cache/long.mp4', const Duration(seconds: 25))]);
      expect(player.done.last, 'close');
      await tap(tester, find.text('Enregistrer'));
      expect(records.documents.rows, hasLength(1));
    });

    testWidgets('can still be cut without a way to play it', (tester) async {
      player.fails = true;
      await open(tester);
      await tap(tester, find.text('Boiterie'));
      await add(tester, 'Choisir une vidéo');
      expect(find.byIcon(Icons.videocam_off_outlined), findsOneWidget);
      slider(tester).onChanged!(10000);
      await tap(tester, find.text('Garder ce passage'));
      expect(phone.shrunk.single.$2, const Duration(seconds: 10));
    });

    testWidgets('is refused by a phone that cannot cut it', (tester) async {
      phone.shrinkFailure = UnsupportedError('no');
      await open(tester);
      await tap(tester, find.text('Boiterie'));
      await add(tester, 'Choisir une vidéo');
      await tap(tester, find.text('Garder ce passage'));
      expect(find.textContaining("Cette vidéo n'a pas pu être allégée"), findsOneWidget);
      expect(find.text('Préparation de la vidéo…'), findsNothing);
      expect(phone.forgotten, ['/cache/long.mp4']);
    });

    testWidgets('is forgotten when the user goes back', (tester) async {
      await open(tester);
      await tap(tester, find.text('Boiterie'));
      await add(tester, 'Choisir une vidéo');
      await tap(tester, find.byType(BackButton));
      expect(phone.shrunk, isEmpty);
      expect(phone.forgotten, ['/cache/long.mp4']);
      expect(find.text('Préparation de la vidéo…'), findsNothing);
      expect(find.text('Enregistrer'), findsOneWidget);
    });
  });

  group('watching one', () {
    setUp(() {
      records = FakeRecords(journal: [_limp], documents: [_video]);
      records.documents.onPhone[_video.path] = mp4;
    });

    testWidgets('it plays, slows down, and can be shared', (tester) async {
      await open(tester);
      await tap(tester, find.bySemanticsLabel('Ouvrir ${_video.name}'));
      expect(player.done.first, 'open /phone/u1/p1/d1.mp4');
      expect(player.done, isNot(contains('play')));
      expect(find.text('0:00 / 0:20'), findsOneWidget);

      await tester.tap(find.byTooltip('Lecture'));
      await tester.pump();
      expect(player.done, contains('play'));
      player.position = const Duration(seconds: 7);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('0:07 / 0:20'), findsOneWidget);

      await tester.tap(find.text('Lent'));
      await tester.pump();
      expect(player.done.last, 'speed 0.5');
      await tester.tap(find.byTooltip('Pause'));
      await tester.pump();
      expect(player.done, contains('pause'));

      // From the beginning, once it is over.
      player.end();
      await tester.pumpAndSettle();
      expect(find.text('0:20 / 0:20'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Lire la vidéo'));
      await tester.pump();
      expect(player.done, contains('seek 0'));

      await tester.tap(find.byTooltip('Partager'));
      await tester.pump();
      expect(shared, [_video]);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(player.done.last, 'close');
    });

    testWidgets('from the server when the phone could not keep it', (tester) async {
      records.documents.onPhone.clear();
      await open(tester);
      await tap(tester, find.bySemanticsLabel('Ouvrir ${_video.name}'));
      expect(player.done.first, 'open https://files.test/u1/p1/d1.mp4');
    });

    testWidgets('a phone that cannot play it says so, and can still share it', (tester) async {
      player.fails = true;
      await open(tester);
      await tap(tester, find.bySemanticsLabel('Ouvrir ${_video.name}'));
      expect(find.textContaining('Tu peux la partager'), findsOneWidget);
      expect(find.byTooltip('Partager'), findsOneWidget);
    });
  });
}
