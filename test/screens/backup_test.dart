import 'dart:async';
import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' show ClientException;
import 'package:pawfolio/backup/backup_archive.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/providers/backup_provider.dart';
import 'package:pawfolio/providers/clock_provider.dart';
import 'package:pawfolio/providers/current_user_id_provider.dart';
import 'package:pawfolio/providers/outbox_provider.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/repositories/outbox.dart';
import 'package:pawfolio/screens/profile/widgets/backup_tiles.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fake_backup.dart';

class _FakeOutbox extends Fake implements Outbox {
  int sent = 0;

  @override
  Future<void> sendAll() async => sent++;
}

void main() {
  late FakeBackupPlace place;
  late FakeBackups backups;
  late _FakeOutbox outbox;
  late List<Pet> pets;
  late int loads;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    place = FakeBackupPlace();
    backups = FakeBackups();
    outbox = _FakeOutbox();
    pets = [const Pet(id: 'rex', ownerId: me, name: 'Rex', species: 'dog')];
    loads = 0;
  });

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          backupPlaceProvider.overrideWithValue(place),
          backupRepositoryProvider.overrideWithValue(backups),
          outboxProvider.overrideWithValue(outbox),
          clockProvider.overrideWithValue(() => DateTime(2026, 12, 24, 10)),
          currentUserIdProvider.overrideWith((ref) => Stream.value(me)),
          petsProvider.overrideWith((ref) async {
            loads++;
            return pets;
          }),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: ListView(
              children: [
                const BackupTile(),
                const RestoreTile(),
                // As the page of the pets does, behind this one.
                Consumer(
                  builder: (context, ref, _) {
                    ref.watch(petsProvider);
                    return const SizedBox.shrink();
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  group('« Sauvegarder »', () {
    final tile = find.text('Sauvegarder');

    testWidgets('hands over everything, and remembers when', (tester) async {
      await open(tester);
      expect(find.text('Tout, avec les photos et les documents'), findsOneWidget);
      await tap(tester, tile);

      expect(place.handedOver, ['Pawfolio, sauvegarde du 24 décembre 2026.zip']);
      final file = BackupReader(InputMemoryStream(place.written!.getBytes()));
      expect(file.backup['pets'], sampleBackup()['pets']);
      // With what was noted without a connection.
      expect(outbox.sent, 1);
      expect(place.cleared, 1);
      expect(find.text('Ta sauvegarde est prête.'), findsOneWidget);
      expect(find.text('La dernière date du 24 décembre 2026'), findsOneWidget);
    });

    testWidgets('says how far along it is', (tester) async {
      final done = Completer<void>();
      backups.delay = done.future;
      await open(tester);
      await tester.tap(tile);
      await tester.pump();
      await tester.pump();
      expect(find.text('Sauvegarde…'), findsOneWidget);
      expect(find.text('Photos et documents : 1 sur 3'), findsOneWidget);
      done.complete();
      await tester.pumpAndSettle();
      expect(tile, findsOneWidget);
    });

    testWidgets('says that some files are nowhere to be found', (tester) async {
      backups.lost = 2;
      await open(tester);
      await tap(tester, tile);
      expect(find.textContaining('sauf 2 fichiers'), findsOneWidget);
    });

    testWidgets('changing one’s mind is no backup', (tester) async {
      place.accepts = false;
      await open(tester);
      await tap(tester, tile);
      expect(find.byType(SnackBar), findsNothing);
      expect(find.textContaining('La dernière'), findsNothing);
      expect(place.cleared, 1);
    });

    testWidgets('a failure is no backup either', (tester) async {
      backups.failure = ClientException('down');
      await open(tester);
      await tap(tester, tile);
      expect(find.textContaining('Impossible de contacter le serveur'), findsOneWidget);
      expect(place.handedOver, isEmpty);
      expect(place.cleared, 1);
      expect(find.textContaining('La dernière'), findsNothing);
    });

    testWidgets('without a pet, there is nothing to save', (tester) async {
      pets = [];
      await open(tester);
      await tap(tester, tile);
      expect(find.textContaining('aucun animal à sauvegarder'), findsOneWidget);
      expect(place.written, isNull);
    });
  });

  group('« Remettre une sauvegarde »', () {
    final tile = find.text('Remettre une sauvegarde').first;
    final action = find.text('Remettre');

    setUp(() async => place.chosen = await zipOf(sampleBackup()));

    CheckboxListTile box(WidgetTester tester, String name) =>
        tester.widget(find.widgetWithText(CheckboxListTile, name));

    testWidgets('brings back a deleted pet', (tester) async {
      backups.loseRex();
      await open(tester);
      final before = loads;
      await tap(tester, tile);

      expect(find.textContaining('Elle date du 20 décembre 2026.'), findsOneWidget);
      expect(find.text('À remettre, avec sa fiche et 5\u00a0éléments'), findsOneWidget);
      expect(box(tester, 'Rex').value, isTrue);
      expect(find.text('Déjà là, rien ne lui manque'), findsOneWidget);
      expect(box(tester, 'Mia').onChanged, isNotNull);
      expect(box(tester, 'Mia').enabled, isFalse);

      await tap(tester, action);
      expect(backups.restored, ['Rex']);
      expect(find.text('Ta sauvegarde est remise.'), findsOneWidget);
      expect(find.byType(CheckboxListTile), findsNothing);
      expect(place.cleared, 1);
      expect(loads, greaterThan(before));
    });

    testWidgets('leaves a pet that is there alone, unless told otherwise', (tester) async {
      backups.current['vet_visits'].clear();
      await open(tester);
      await tap(tester, tile);
      expect(find.text('Déjà là, il lui manque 1\u00a0élément'), findsOneWidget);
      expect(box(tester, 'Rex').value, isFalse);

      await tap(tester, action);
      expect(find.text('Choisis au moins un animal.'), findsOneWidget);
      expect(backups.restored, isEmpty);

      await tap(tester, find.text('Rex'));
      await tap(tester, action);
      expect(backups.restored, ['Rex']);
    });

    testWidgets('says when nothing is missing', (tester) async {
      await open(tester);
      await tap(tester, tile);
      expect(find.textContaining('Il ne te manque rien'), findsOneWidget);
      expect(action, findsNothing);
      expect(place.cleared, 1);
    });

    testWidgets('names the vets that come along', (tester) async {
      backups.loseRex();
      backups.current['favorite_vets'].removeWhere((vet) => vet['place_id'] == 'osm/2');
      await open(tester);
      await tap(tester, tile);
      expect(find.text('Avec ton vétérinaire favori : Clinique du Port.'), findsOneWidget);
    });

    testWidgets('can be tried again after a failure', (tester) async {
      backups.loseRex();
      backups.failure = ClientException('down');
      await open(tester);
      await tap(tester, tile);
      await tap(tester, action);
      expect(find.textContaining('Impossible de contacter le serveur'), findsOneWidget);
      expect(place.cleared, 0);

      backups.failure = null;
      await tap(tester, action);
      expect(backups.restored, ['Rex']);
      expect(place.cleared, 1);
    });

    testWidgets('goes on out of sight', (tester) async {
      backups.loseRex();
      final done = Completer<void>();
      backups.delay = done.future;
      await open(tester);
      await tap(tester, tile);
      await tester.tap(action);
      await tester.pump();
      expect(find.text('Photos et documents : 1 sur 2'), findsOneWidget);
      expect(box(tester, 'Rex').enabled, isFalse);

      await tester.tap(find.byTooltip('Fermer'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(CheckboxListTile), findsNothing);
      expect(place.cleared, 0);

      done.complete();
      await tester.pumpAndSettle();
      expect(backups.restored, ['Rex']);
      expect(find.text('Ta sauvegarde est remise.'), findsOneWidget);
      expect(place.cleared, 1);
    });

    testWidgets('closing the sheet adds nothing', (tester) async {
      backups.loseRex();
      await open(tester);
      await tap(tester, tile);
      await tap(tester, find.byTooltip('Fermer'));
      expect(backups.restored, isEmpty);
      expect(place.cleared, 1);
    });

    testWidgets('choosing none, or something else', (tester) async {
      await open(tester);
      place.chosen = null;
      await tap(tester, tile);
      expect(find.byType(SnackBar), findsNothing);

      place.chosen = utf8.encode('%PDF-1.7');
      await tap(tester, tile);
      expect(find.text("Ce fichier n'est pas une sauvegarde de Pawfolio."), findsOneWidget);
      expect(tile, findsOneWidget);
    });
  });
}
