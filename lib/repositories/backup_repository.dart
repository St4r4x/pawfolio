import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../backup/backup.dart';
import '../backup/backup_archive.dart';
import '../documents.dart';
import '../export/share_file.dart' show safeFileName;
import '../models/pet_document.dart';
import '../pet_photos.dart';
import '../videos.dart';
import 'documents_repository.dart';
import 'household_repository.dart';
import 'offline_copies.dart';

/// Told how far along a long task is, in photos and documents.
typedef OnProgress = void Function(int done, int total);

/// Long enough for the largest file on a slow connection. Without a limit, a connection
/// that is lost halfway would never be heard of again.
const _longest = Duration(minutes: 2);

/// How many rows go in one request, in either direction. The server never answers with more
/// than a thousand.
const _page = 500;

/// Takes everything out of an account, and puts it back.
class BackupRepository {
  BackupRepository(this._client, this._documents, this._videos);

  final SupabaseClient _client;
  final DocumentsRepository _documents;
  final VideoTools _videos;

  StorageFileApi _bucket(String name) => _client.storage.from(name);

  /// Writes the whole account with [writer]. Returns how many files couldn't be found
  /// anywhere: that is no reason to have no backup at all.
  Future<int> save(
    BackupWriter writer, {
    required DateTime now,
    required OnProgress onProgress,
  }) async {
    final account = await _account(now);
    final folders = _folders(account['pets']);
    final taken = <String>{};

    /// One of its own: a pet can have two documents called "Ordonnance".
    String nameOf(Object? petId, String name) {
      final dot = name.lastIndexOf('.');
      final [start, end] = [name.substring(0, dot), name.substring(dot)];
      for (var count = 1; ; count++) {
        final path =
            '${folders[petId]}/${safeFileName(count == 1 ? name : '$start ($count)$end')}';
        if (taken.add(path.toLowerCase())) return path;
      }
    }

    final wanted = [
      for (final pet in account['pets'])
        if (petPhotoPath(pet['photo_url'] as String?) case final path?)
          (
            id: pet['id'] as String,
            name: nameOf(pet['id'], 'Photo${_extensionOf(path)}'),
            fetch: () => _bucket(petPhotosBucket).download(path),
          ),
      for (final row in account['documents'])
        // One that was added while the pets were being read can wait for the next backup.
        if (folders.containsKey(row['pet_id']))
          (
            id: row['id'] as String,
            name: nameOf(row['pet_id'], PetDocument.fromJson(row).fileName),
            fetch: () => _documents.download(row['path'] as String),
          ),
    ];
    final files = <String, String>{};
    for (final (index, (:id, :name, :fetch)) in wanted.indexed) {
      onProgress(index, wanted.length);
      final bytes = await _found(fetch);
      if (bytes == null) continue;
      writer.add(name, bytes);
      files[id] = name;
    }
    onProgress(wanted.length, wanted.length);
    await writer.finish(Backup(madeOn: now, tables: account.tables, files: files));
    return wanted.length - files.length;
  }

  /// A folder for each pet. Two of them may have the same name.
  static Map<Object?, String> _folders(Rows pets) {
    final taken = <String>{};
    return {
      for (final pet in pets)
        pet['id']: () {
          final name = safeFileName((pet['name'] as String).trim());
          for (var count = 1; ; count++) {
            final folder = count == 1 ? name : '$name ($count)';
            if (taken.add(folder.toLowerCase())) return folder;
          }
        }(),
    };
  }

  static String _extensionOf(String path) => path.substring(path.lastIndexOf('.'));

  /// Null when the server no longer has it.
  static Future<Uint8List?> _found(Future<Uint8List> Function() fetch) async {
    try {
      return await fetch().timeout(_longest);
    } on StorageException catch (error) {
      // For a download, the server's answer is in the message, and its own status differs.
      final isGone = error.statusCode == '404' || error.message.contains('not_found');
      if (!isGone) rethrow;
      debugPrint('Left out of the backup: $error');
      return null;
    }
  }

  /// What [backup] has and the account doesn't.
  Future<Restoration> compare(Backup backup) async {
    final (account, people) = await (
      _account(DateTime.now()),
      HouseholdRepository(_client).fetchPeople(),
    ).wait;
    return Restoration.plan(
      backup,
      current: account,
      userId: _client.auth.currentUser!.id,
      people: {for (final person in people) person.userId},
    );
  }

  /// Adds [pets], and the vets of [restoration], whose files [reader] has. What is already
  /// there by now is left as it is: this can be done again after a failure.
  Future<void> restore(
    Restoration restoration,
    Iterable<PetToRestore> pets,
    BackupReader reader, {
    required OnProgress onProgress,
  }) async {
    final total = pets.fold(
      0,
      (sum, pet) => sum + pet.documents.length + (pet.photo == null ? 0 : 1),
    );
    var done = 0;
    onProgress(done, total);
    await _add('favorite_vets', restoration.vets);
    for (final pet in pets) {
      if (pet.row case final row?) {
        // First: once the pet is there, nobody would know that its photo isn't.
        final photo = await _sendPhoto(pet, reader);
        await _add('pets', [
          {...row, 'photo_url': photo},
        ]);
        if (photo != null) onProgress(++done, total);
      }
      await _addRecords(pet);
      for (final document in pet.documents) {
        await _addDocument(pet, document, reader);
        onProgress(++done, total);
      }
    }
  }

  Future<void> _addRecords(PetToRestore pet) async {
    for (final MapEntry(key: table, value: rows) in pet.records.entries) {
      await _add(table, table == 'treatments' ? pet.treatmentsBeforeTicks : rows);
    }
    for (final MapEntry(key: id, value: stock) in pet.stocks.entries) {
      await _client.from('treatments').update({'stock': stock}).eq('id', id);
    }
  }

  /// Returns its new address.
  Future<String?> _sendPhoto(PetToRestore pet, BackupReader reader) async {
    final name = pet.photo;
    if (name == null) return null;
    final extension = _extensionOf(name);
    final path = '${pet.ownerId}/${pet.id}$extension';
    await _send(
      petPhotosBucket,
      path,
      reader.read(name),
      extension == '.png' ? 'image/png' : 'image/jpeg',
    );
    return _bucket(petPhotosBucket).getPublicUrl(path);
  }

  Future<void> _addDocument(
    PetToRestore pet,
    DocumentToRestore document,
    BackupReader reader,
  ) async {
    final (:file, :row) = document;
    // In the folder of the pet's owner, as DocumentsRepository does.
    final path = '${pet.ownerId}/${pet.id}/${row['id']}${_extensionOf(row['path'] as String)}';
    final bytes = reader.read(file);
    final mimeType = row['mime_type'] as String;
    await _send(petDocumentsBucket, path, bytes, mimeType);
    if (DocumentKind.of(mimeType) == DocumentKind.video) await _sendPicture(path, bytes);
    await _add('documents', [
      {...row, 'path': path},
    ]);
  }

  /// The picture of the [video] at [path], which the backup doesn't have. Without it, an icon
  /// is shown in its place.
  Future<void> _sendPicture(String path, Uint8List video) async {
    try {
      final picture = await _videos.pictureOf(video);
      await _send(petDocumentsBucket, PetDocument.pictureOfVideo(path), picture, 'image/jpeg');
    } catch (error) {
      debugPrint('Could not draw a video: $error');
    }
  }

  /// Over what an interrupted attempt may have left there.
  Future<void> _send(String bucket, String path, Uint8List bytes, String mimeType) =>
      _bucket(bucket)
          .uploadBinary(path, bytes, fileOptions: FileOptions(contentType: mimeType, upsert: true))
          .timeout(_longest);

  Future<void> _add(String table, Rows rows) async {
    for (var start = 0; start < rows.length; start += _page) {
      await _client
          .from(table)
          .upsert(
            rows.sublist(start, min(start + _page, rows.length)),
            onConflict: backupTables[table]!.join(','),
            ignoreDuplicates: true,
          )
          .timeout(_longest);
    }
  }

  Future<Backup> _account(DateTime now) async => Backup(
    madeOn: now,
    tables: Map.fromEntries(
      await Future.wait([
        for (final MapEntry(key: table, value: key) in backupTables.entries)
          _readAll(table, key).then((rows) => MapEntry(table, rows)),
      ]),
    ),
  );

  /// Every row of [table] that the user may see, always in the same order: a page must start
  /// where the last one ended.
  Future<Rows> _readAll(String table, List<String> key) async {
    final rows = <Map<String, dynamic>>[];
    while (true) {
      var query = _client.from(table).select().order(key.first, ascending: true);
      for (final column in key.skip(1)) {
        query = query.order(column, ascending: true);
      }
      final page = await query.range(rows.length, rows.length + _page - 1).timeout(_longest);
      rows.addAll(page);
      if (page.length < _page) return rows;
    }
  }
}
