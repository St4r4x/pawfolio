import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../browser.dart';
import '../models/pet_document.dart';
import '../videos.dart';
import 'documents_provider.dart';

final videoToolsProvider = Provider((ref) => VideoTools.ofThisPhone());

/// Films, or lets the user choose a video, and returns where it is. Null when they cancel.
typedef VideoPicker = Future<String?> Function(DocumentOrigin origin);

final videoPickerProvider = Provider<VideoPicker>(
  (ref) => (origin) async => (await ImagePicker().pickVideo(
    source: origin == DocumentOrigin.film ? ImageSource.camera : ImageSource.gallery,
    // Most cameras stop by themselves. The others leave a longer video, to be cut.
    maxDuration: longestVideo,
  ))?.path,
);

/// Makes a video of the documents bucket ready to be played.
typedef VideoOpener = Future<OpenVideo> Function(PetDocument document);

final videoOpenerProvider = Provider<VideoOpener>((ref) {
  final repository = ref.watch(documentsRepositoryProvider);
  final tools = ref.watch(videoToolsProvider);
  if (ref.watch(browserProvider) != null) {
    return (document) async => tools.openBytes(await repository.download(document.path));
  }
  return (document) async => tools.open(
    await repository.locate(document.path) ??
        // No room left to keep it.
        '${await repository.link(document.path)}',
  );
});
