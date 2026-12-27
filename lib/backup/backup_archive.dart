import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../formatting.dart';
import 'backup.dart';

/// The rows of the database, in the file. The rest is there to be opened without the app.
const _tables = 'pawfolio.json';
const _readMe = 'LISEZ-MOI.txt';

/// Writes a backup as a ZIP, one file after the other: on a phone, they never are in memory
/// all at once.
class BackupWriter {
  BackupWriter(this._output, {required DateTime madeOn}) {
    _zip.startEncode(_output, modified: madeOn);
  }

  final OutputStream _output;
  final _zip = ZipEncoder();

  /// Photos and PDFs hardly get any smaller: they are stored as they are.
  void add(String name, Uint8List bytes) =>
      _zip.add(ArchiveFile.noCompress(name, bytes.length, bytes));

  /// The last thing to write: a file cut short has none, and can't pass for a backup.
  Future<void> finish(Backup backup) async {
    _zip
      ..add(
        ArchiveFile.string(
          _readMe,
          'Sauvegarde de Pawfolio du ${fullDate(backup.madeOn)}.\r\n\r\n'
          'Pour la remettre dans Pawfolio : Profil, « Mes données », « Remettre une '
          'sauvegarde », puis choisis le fichier ZIP entier.\r\n\r\n'
          'Les photos et les documents de chaque animal sont dans son dossier : ils '
          "s'ouvrent aussi sans Pawfolio.\r\n",
        ),
      )
      ..add(ArchiveFile.string(_tables, jsonEncode(backup)))
      ..endEncode();
    await _output.close();
  }

  Future<void> cancel() => _output.close();
}

/// Reads what [BackupWriter] wrote, each file when it is needed.
class BackupReader {
  BackupReader._(this._input, this._archive, this.backup);

  /// Throws a [RejectedBackup] when [input] is anything else.
  factory BackupReader(InputStream input) {
    final Archive archive;
    final Object? json;
    try {
      archive = ZipDecoder().decodeStream(input);
      json = jsonDecode(utf8.decode(_bytes(archive, _tables)));
    } catch (error) {
      input.closeSync();
      throw error is RejectedBackup ? error : const RejectedBackup.unreadable();
    }
    return BackupReader._(input, archive, Backup.fromJson(json));
  }

  final InputStream _input;
  final Archive _archive;
  final Backup backup;

  /// Throws a [RejectedBackup] when it isn't what was written.
  Uint8List read(String name) => _bytes(_archive, name);

  static Uint8List _bytes(Archive archive, String name) {
    final file = archive.find(name);
    if (file == null) throw const RejectedBackup.unreadable();
    final Uint8List bytes;
    try {
      // Not through the file itself, which would keep them all in memory.
      bytes = (file.rawContent!.getStream()..reset()).toUint8List();
    } catch (_) {
      throw const RejectedBackup.damaged();
    }
    if (getCrc32(bytes) != file.crc32) throw const RejectedBackup.damaged();
    return bytes;
  }

  void close() => _input.closeSync();
}
