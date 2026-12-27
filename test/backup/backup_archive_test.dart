import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/backup/backup.dart';
import 'package:pawfolio/backup/backup_archive.dart';
import 'package:pawfolio/backup/backup_place_io.dart';

import '../fake_backup.dart';

void main() {
  final backup = sampleBackup();

  Matcher rejects(String why) =>
      throwsA(isA<RejectedBackup>().having((e) => e.message, 'message', contains(why)));

  test('gives back what was put in it, as often as it is asked', () async {
    final reader = BackupReader(InputMemoryStream(await zipOf(backup)));
    expect(reader.backup['pets'], backup['pets']);
    for (var time = 0; time < 2; time++) {
      expect(utf8.decode(reader.read('Rex/Photo.jpg')), 'contenu de Rex/Photo.jpg');
      expect(utf8.decode(reader.read('Rex/Ordonnance.pdf')), 'contenu de Rex/Ordonnance.pdf');
    }
  });

  test('anyone can open it, and read what it is', () async {
    final files = ZipDecoder().decodeBytes(await zipOf(backup));
    expect(files.map((file) => file.name), [
      'Rex/Photo.jpg',
      'Rex/Ordonnance.pdf',
      'LISEZ-MOI.txt',
      'pawfolio.json',
    ]);
    expect(utf8.decode(files.find('LISEZ-MOI.txt')!.content), contains('du 20 décembre 2026'));
    expect(files.first.lastModDateTime, DateTime.utc(2026, 12, 20, 18, 30));
  });

  test('another file is told apart', () async {
    final other = ZipEncoder().encodeBytes(Archive()..add(ArchiveFile.string('a.txt', 'a')));
    final whole = await zipOf(backup);
    for (final bytes in [
      Uint8List(0),
      utf8.encode('%PDF-1.7 et la suite'),
      other,
      // The download stopped halfway.
      whole.sublist(0, whole.length ~/ 2),
    ]) {
      expect(() => BackupReader(InputMemoryStream(bytes)), rejects("n'est pas une sauvegarde"));
    }
  });

  test('a damaged document is not taken for the real one', () async {
    final bytes = Uint8List.fromList(await zipOf(backup));
    final start = latin1.decode(bytes).indexOf('contenu de Rex/Ordonnance');
    bytes[start] ^= 1;
    final reader = BackupReader(InputMemoryStream(bytes));
    expect(() => reader.read('Rex/Ordonnance.pdf'), rejects('abîmée'));
    expect(reader.read('Rex/Photo.jpg'), isNotEmpty);
  });

  group('on Android', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    const channel = MethodChannel('pawfolio/backups');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    late Directory cache;
    late PhonePlace place;
    late Future<Object?> Function(MethodCall call) answer;

    setUp(() {
      cache = Directory.systemTemp.createTempSync('pawfolio');
      place = PhonePlace(cache: () async => cache);
      messenger.setMockMethodCallHandler(channel, (call) => answer(call));
      addTearDown(() {
        messenger.setMockMethodCallHandler(channel, null);
        cache.deleteSync(recursive: true);
      });
    });

    test('goes through a file, both ways, that is gone afterwards', () async {
      late Uint8List kept;
      answer = (call) async {
        final arguments = call.arguments as Map;
        switch (call.method) {
          case 'save':
            expect(arguments['name'], 'Sauvegarde.zip');
            kept = File(arguments['from'] as String).readAsBytesSync();
          case 'pick':
            File(arguments['to'] as String).writeAsBytesSync(kept);
        }
        return true;
      };
      final writer = BackupWriter(await place.create(), madeOn: backup.madeOn)
        // Several times what is read at once.
        ..add('Rex/Photo.jpg', Uint8List(300000)..fillRange(1000, 2000, 7))
        ..add('Rex/Ordonnance.pdf', utf8.encode('ordonnance'));
      await writer.finish(backup);
      expect(await place.handOver('Sauvegarde.zip'), isTrue);

      final reader = BackupReader((await place.pick())!);
      for (var time = 0; time < 2; time++) {
        expect(reader.read('Rex/Photo.jpg').where((byte) => byte == 7), hasLength(1000));
        expect(utf8.decode(reader.read('Rex/Ordonnance.pdf')), 'ordonnance');
      }
      reader.close();
      await place.clear();
      expect(cache.listSync(), isEmpty);
    });

    test('the user can change their mind', () async {
      answer = (_) async => false;
      expect(await place.handOver('Sauvegarde.zip'), isFalse);
      expect(await place.pick(), isNull);
    });

    test('says so when the place they chose fails', () async {
      answer = (_) async => throw PlatformException(code: 'backup');
      await expectLater(place.handOver('Sauvegarde.zip'), rejects("n'a pas pu être enregistré"));
      await expectLater(place.pick(), rejects("n'a pas pu être lu"));
    });
  });
}
