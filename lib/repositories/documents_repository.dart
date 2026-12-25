import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../documents.dart';
import '../models/pet_document.dart';
import 'offline_copies.dart';

const petDocumentsBucket = 'pet-documents';

/// Long enough to open a file on a slow connection.
const _linkLifetime = Duration(minutes: 5);

class DocumentsRepository {
  DocumentsRepository(this._client, {this._load = loadFromServer});

  final SupabaseClient _client;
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

  /// Sends [file], for a pet as a whole or for one of its records.
  Future<void> add(PickedDocument file, {required String petId, DocumentRecord? record}) async {
    // In the folder of the pet's owner, who may be someone else in the household:
    // the file stays with the pet when they part.
    final pet = await _client.from('pets').select('owner_id').eq('id', petId).single();
    final path = '${pet['owner_id']}/$petId/${const Uuid().v4()}.${file.type.extension}';
    await _files.uploadBinary(
      path,
      file.bytes,
      fileOptions: FileOptions(contentType: file.type.mimeType),
    );
    try {
      await _client.from('documents').insert({
        'pet_id': petId,
        'source': record?.source.json,
        'record_id': record?.id,
        'name': file.name,
        'path': path,
        'mime_type': file.type.mimeType,
      });
    } catch (_) {
      // Nothing would ever show the file.
      await _deleteFile(path);
      rethrow;
    }
  }

  Future<void> rename(PetDocument document, String name) async {
    await _client.from('documents').update({'name': name}).eq('id', document.id);
  }

  Future<void> delete(PetDocument document) async {
    await _client.from('documents').delete().eq('id', document.id);
    await _deleteFile(document.path);
  }

  /// A link to the file at [path], which stops working after its [lifetime].
  Future<Uri> link(String path, {Duration lifetime = _linkLifetime}) async =>
      Uri.parse(await _files.createSignedUrl(path, lifetime.inSeconds));

  /// The file at [path] itself, to hand it to another app: a link would stop working.
  Future<Uint8List> download(String path) => _files.download(path);

  /// Failing to clean up is not worth reporting: the document is gone from the
  /// app, and its file is private.
  Future<void> _deleteFile(String path) async {
    try {
      await _files.remove([path]);
    } catch (error) {
      debugPrint('Could not delete a document file: $error');
    }
  }
}
