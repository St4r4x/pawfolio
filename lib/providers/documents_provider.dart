import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../browser.dart';
import '../documents.dart';
import '../export/open_file.dart';
import '../export/share_file.dart';
import '../formatting.dart';
import '../models/pet_document.dart';
import '../photo_crop.dart';
import '../photo_details.dart';
import '../repositories/documents_repository.dart';
import '../repositories/kept_files.dart';
import '../widgets/ready_sheet.dart';
import 'current_user_id_provider.dart';
import 'link_opener_provider.dart';
import 'offline_provider.dart';

final documentsRepositoryProvider = Provider(
  (ref) => DocumentsRepository(
    Supabase.instance.client,
    KeptFiles.ofThisPhone(),
    load: ref.watch(offlineCopiesProvider).load,
  ),
);

final documentsProvider = FutureProvider.family<List<PetDocument>, String>((ref, petId) {
  // Watched only to invalidate this cache when the signed-in user changes;
  // the id itself isn't used (see current_user_id_provider.dart).
  ref.watch(currentUserIdProvider);
  return ref.watch(documentsRepositoryProvider).fetchForPet(petId);
});

/// Opens a PDF in the user's own reader.
typedef PdfOpener = Future<void> Function(PetDocument document);

final pdfOpenerProvider = Provider<PdfOpener>((ref) {
  final repository = ref.watch(documentsRepositoryProvider);
  final openLink = ref.watch(linkOpenerProvider);
  if (ref.watch(browserProvider) != null) {
    return (document) async {
      final PetDocument(:name, :path) = document;
      // Only the page itself can read what it keeps: without a connection, the file has to
      // be handed over.
      final copy = ref.read(copyDateProvider) == null ? null : await repository.kept(path);
      if (copy != null) {
        return showReadySheet(
          title: name,
          action: 'Ouvrir avec une autre app',
          onTap: () => shareFile(copy, document.mimeType, document.fileName),
        );
      }
      final link = await repository.link(path);
      return showReadySheet(title: name, action: 'Ouvrir le PDF', onTap: () => openLink(link));
    };
  }
  return (document) async {
    final PetDocument(:path, :mimeType, :fileName) = document;
    final file = await repository.locate(path);
    if (file != null && await openInReader(file, mimeType: mimeType, name: fileName)) return;
    // The phone's browser may do without a reader.
    await openLink(await repository.link(path));
  };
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

enum DocumentOrigin {
  camera,
  gallery,
  pdf,

  /// These two go through videoPickerProvider.
  film,
  video;

  bool get isVideo => this == film || this == video;
}

/// Lets the user choose photos or PDF files on their phone. Returns none when they cancel.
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
    DocumentOrigin.film || DocumentOrigin.video => throw ArgumentError.value(origin),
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

/// A photo chosen for an album, not sent yet, and the day it was taken as far as the phone
/// knows.
typedef PickedPhoto = ({PickedDocument file, DateTime takenOn});

/// Lets the user take a photo or choose some. Returns none when they cancel.
typedef AlbumPicker = Future<List<PickedPhoto>> Function(DocumentOrigin origin);

final albumPickerProvider = Provider<AlbumPicker>((ref) => _pickPhotos);

Future<List<PickedPhoto>> _pickPhotos(DocumentOrigin origin) async {
  // A browser that makes a photo smaller loses its date on the way: there, it is done below.
  const size = kIsWeb ? null : _albumSize;
  const quality = kIsWeb ? null : _photoQuality;
  final picker = ImagePicker();
  final files = switch (origin) {
    DocumentOrigin.camera => [
      ?await picker.pickImage(
        source: ImageSource.camera,
        imageQuality: quality,
        maxWidth: size,
        maxHeight: size,
      ),
    ],
    _ => await picker.pickMultiImage(imageQuality: quality, maxWidth: size, maxHeight: size),
  };
  final photos = <PickedPhoto>[];
  // One after the other: together, they could fill the memory.
  for (final file in files) {
    final bytes = await file.readAsBytes();
    final takenOn = dayOfPhoto(bytes, modified: await file.lastModified(), now: DateTime.now());
    photos.add((
      file: PickedDocument.check(
        PetDocument.nameOfPhoto(takenOn),
        withoutPhotoDetails(await shrunkPhoto(bytes, _albumSize.round())),
      ),
      takenOn: takenOn,
    ));
  }
  return photos;
}

/// A phone's screen, and a little more to look closer. Many of them have to fit where the
/// documents are kept.
const _albumSize = 1600.0;
