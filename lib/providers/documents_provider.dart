import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../documents.dart';
import '../export/share_file.dart';
import '../formatting.dart';
import '../models/pet_document.dart';
import '../photo_details.dart';
import '../repositories/documents_repository.dart';
import 'current_user_id_provider.dart';
import 'offline_provider.dart';

final documentsRepositoryProvider = Provider(
  (ref) => DocumentsRepository(
    Supabase.instance.client,
    load: ref.watch(offlineCopiesProvider).load,
  ),
);

final documentsProvider = FutureProvider.family<List<PetDocument>, String>((ref, petId) {
  // Watched only to invalidate this cache when the signed-in user changes;
  // the id itself isn't used (see current_user_id_provider.dart).
  ref.watch(currentUserIdProvider);
  return ref.watch(documentsRepositoryProvider).fetchForPet(petId);
});

/// Where to get the photo at a path of the documents bucket, for its small picture in
/// the list. By path: renaming a document must not download its photo again.
final documentPreviewProvider = FutureProvider.family<Uri, String>((ref, path) {
  ref.watch(currentUserIdProvider);
  return ref.watch(documentsRepositoryProvider).link(path, lifetime: const Duration(hours: 1));
});

/// Hands a document to whichever app the user picks.
typedef DocumentSharer = Future<void> Function(PetDocument document);

final documentSharerProvider = Provider<DocumentSharer>((ref) {
  final repository = ref.watch(documentsRepositoryProvider);
  return (document) async => shareFile(
    await repository.download(document.path),
    document.mimeType,
    document.fileName,
  );
});

enum DocumentOrigin { camera, gallery, pdf }

/// Lets the user choose files on their phone. Returns none when they cancel.
typedef DocumentPicker = Future<List<PickedDocument>> Function(DocumentOrigin origin);

final documentPickerProvider = Provider<DocumentPicker>((ref) => _pickDocuments);

Future<List<PickedDocument>> _pickDocuments(DocumentOrigin origin) async {
  final files = switch (origin) {
    DocumentOrigin.camera => [
      ?await ImagePicker().pickImage(
        source: ImageSource.camera,
        imageQuality: _photoQuality,
        maxWidth: _photoSize,
        maxHeight: _photoSize,
      ),
    ],
    DocumentOrigin.gallery => await ImagePicker().pickMultiImage(
      imageQuality: _photoQuality,
      maxWidth: _photoSize,
      maxHeight: _photoSize,
    ),
    DocumentOrigin.pdf => await openFiles(
      acceptedTypeGroups: const [
        XTypeGroup(label: 'PDF', extensions: ['pdf'], mimeTypes: ['application/pdf']),
      ],
    ),
  };
  return [
    for (final file in files)
      PickedDocument.check(
        // A photo's own name is a string of digits.
        origin == DocumentOrigin.pdf ? file.name : 'Photo du ${shortDate(DateTime.now())}',
        withoutPhotoDetails(await file.readAsBytes()),
      ),
  ];
}

/// Small print has to stay readable.
const _photoSize = 2400.0;
const _photoQuality = 85;
