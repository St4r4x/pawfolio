import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../date_only.dart';
import '../documents.dart';
import '../error_message.dart';
import '../models/pet_document.dart';
import 'kept_files.dart';
import 'offline_copies.dart';

const petDocumentsBucket = 'pet-documents';

/// Long enough to open a file on a slow connection.
const _linkLifetime = Duration(minutes: 5);

/// How much [DocumentsRepository.keepAll] may download each time the app is started. The
/// phone may be far from home, with little data left.
const _allowance = 50 * 1024 * 1024;

class DocumentsRepository {
  DocumentsRepository(this._client, this._phone, {this._load = loadFromServer});

  final SupabaseClient _client;

  /// Where the files are kept, to be opened without a connection.
  final KeptFiles _phone;
  final LoadRows _load;

  StorageFileApi get _files => _client.storage.from(petDocumentsBucket);

  Future<List<PetDocument>> fetchForPet(String petId) async {
    final rows = await _load(
      'documents/$petId',
      () => _client
          .from('documents')
          .select()
          .eq('pet_id', petId)
          .order('created_at', ascending: false),
    );
    return rows.map(PetDocument.fromJson).toList();
  }

  /// Sends [file], for a pet as a whole or for one of its records, or for its album when it is
  /// a photo that was [takenOn] some day.
  Future<void> add(
    PickedDocument file, {
    required String petId,
    DocumentRecord? record,
    DateTime? takenOn,
  }) async {
    // In the folder of the pet's owner, who may be someone else in the household:
    // the file stays with the pet when they part.
    final pet = await _client.from('pets').select('owner_id').eq('id', petId).single();
    final path = '${pet['owner_id']}/$petId/${const Uuid().v4()}.${file.type.extension}';
    await _send(path, file.bytes, file.type.mimeType);
    try {
      if (file.picture case final picture?) {
        await _send(PetDocument.pictureOfVideo(path), picture, 'image/jpeg');
      }
      await _client.from('documents').insert({
        'pet_id': petId,
        'source': record?.source.json,
        'record_id': record?.id,
        'name': file.name,
        'path': path,
        'mime_type': file.type.mimeType,
        // Not said about a paper.
        if (takenOn != null) 'taken_on': dateOnly(takenOn),
      });
    } catch (_) {
      // Nothing would ever show the file.
      await _deleteFiles(_filesOf(path, file.kind));
      rethrow;
    }
    await _onPhone(() => _phone.write(path, file.bytes));
    if (file.picture case final picture?) {
      await _onPhone(() => _phone.write(PetDocument.pictureOfVideo(path), picture));
    }
  }

  Future<void> _send(String path, Uint8List bytes, String mimeType) =>
      _files.uploadBinary(path, bytes, fileOptions: FileOptions(contentType: mimeType));

  /// The document at [path], and the picture that a video comes with.
  static List<String> _filesOf(String path, DocumentKind kind) => [
    path,
    if (kind == DocumentKind.video) PetDocument.pictureOfVideo(path),
  ];

  Future<void> rename(PetDocument document, String name) async {
    await _client.from('documents').update({'name': name}).eq('id', document.id);
  }

  /// Changes what is said about a [photo] of the album.
  Future<void> describe(PetDocument photo, {required DateTime takenOn, String? caption}) async {
    await _client
        .from('documents')
        .update({
          'name': PetDocument.nameOfPhoto(takenOn, caption: caption),
          'taken_on': dateOnly(takenOn),
        })
        .eq('id', photo.id);
  }

  Future<void> delete(PetDocument document) async {
    await _client.from('documents').delete().eq('id', document.id);
    final files = _filesOf(document.path, document.kind);
    await _onPhone(() => _phone.remove(files));
    await _deleteFiles(files);
  }

  /// A link to the file at [path], which soon stops working.
  Future<Uri> link(String path) async =>
      Uri.parse(await _files.createSignedUrl(path, _linkLifetime.inSeconds));

  /// The file at [path] when it is on the phone, or null.
  Future<Uint8List?> kept(String path) => _onPhone(() => _phone.read(path));

  /// The file at [path], which stays on the phone from then on.
  Future<Uint8List> download(String path) async => await kept(path) ?? await _fetch(path);

  final _fetching = <String, Future<Uint8List>>{};

  /// Once, even when a page needs it while all the others are being kept.
  Future<Uint8List> _fetch(String path) => _fetching[path] ??= () async {
    try {
      final user = _client.auth.currentUser?.id;
      final bytes = await _files.download(path);
      // Signed out in the meantime: nothing may be left behind.
      if (_client.auth.currentUser?.id == user) {
        await _onPhone(() => _phone.write(path, bytes));
      }
      return bytes;
    } finally {
      _fetching.remove(path)?.ignore();
    }
  }();

  /// Where another app can read the file at [path]. Null when it can't be kept.
  Future<String?> locate(String path) async {
    await download(path);
    return _onPhone(() => _phone.locate(path));
  }

  /// A prescription is of use without a connection, more than a photo of the album.
  static int _byNeed(PetDocument a, PetDocument b) => switch ((a.takenOn, b.takenOn)) {
    (null, _?) => -1,
    (_?, null) => 1,
    _ => b.createdAt.compareTo(a.createdAt),
  };

  bool _isKeeping = false;
  int _left = _allowance;

  /// Keeps [documents] on the phone, the papers before the album and the latest first, and
  /// forgets all the others. What can't be downloaded this time will be the next. A video,
  /// much heavier, only comes once it is watched, and then stays: its picture does for the
  /// lists.
  Future<void> keepAll(Iterable<PetDocument> documents) async {
    if (_isKeeping) return;
    _isKeeping = true;
    try {
      final there = await _onPhone(_phone.list);
      if (there == null) return;
      final sorted = [...documents]..sort(_byNeed);
      final all = {for (final document in sorted) ..._filesOf(document.path, document.kind)};
      final wanted = {for (final document in sorted) document.picture ?? document.path};
      await _onPhone(() => _phone.remove(there.difference(all)));
      for (final path in wanted.difference(there)) {
        if (_left <= 0) return;
        try {
          _left -= (await _fetch(path)).length;
        } catch (error) {
          if (isUnreachable(error)) return;
          debugPrint('Could not keep a document: $error');
        }
      }
    } finally {
      _isKeeping = false;
    }
  }

  /// Forgets every file, for whoever uses the phone next.
  Future<void> forgetAll() => _onPhone(_phone.clear);

  /// The phone may have no room left, and a browser may refuse to keep anything. Documents
  /// then only open with a connection.
  Future<T?> _onPhone<T>(Future<T?> Function() action) async {
    try {
      return await action();
    } catch (error) {
      debugPrint('Could not use the files on the phone: $error');
      return null;
    }
  }

  /// Failing to clean up is not worth reporting: the document is gone from the
  /// app, and its file is private.
  Future<void> _deleteFiles(List<String> paths) async {
    try {
      await _files.remove(paths);
    } catch (error) {
      debugPrint('Could not delete a document file: $error');
    }
  }
}
