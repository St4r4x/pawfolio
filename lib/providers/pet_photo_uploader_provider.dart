import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../documents.dart';
import '../pet_photos.dart';
import '../photo_details.dart';

/// Picks an image from [source], uploads it to the `pet-photos` bucket, and
/// returns its public URL — or null if the user cancelled the picker.
///
/// The photo goes to the folder of [ownerId], the pet's owner: the user, unless
/// told otherwise.
typedef PetPhotoUploader = Future<String?> Function(ImageSource source, {String? ownerId});

final petPhotoUploaderProvider = Provider<PetPhotoUploader>((ref) => _uploadPetPhoto);

Future<String?> _uploadPetPhoto(ImageSource source, {String? ownerId}) async {
  final picked = await ImagePicker().pickImage(
    source: source,
    imageQuality: 85,
    // As wide as a phone's screen: the pet's page shows it edge to edge.
    maxWidth: 1280,
    maxHeight: 1280,
  );
  if (picked == null) return null;

  final bytes = withoutPhotoDetails(await picked.readAsBytes());
  // Told from the content first: a browser that makes a photo smaller may also change its
  // format, and still call it by the old one.
  final mimeType = DocumentType.of(bytes)?.mimeType ?? picked.mimeType ?? 'image/jpeg';
  final ext = mimeType == 'image/png' ? 'png' : 'jpg';
  final folder = ownerId ?? Supabase.instance.client.auth.currentUser!.id;
  final path = '$folder/${DateTime.now().millisecondsSinceEpoch}.$ext';

  final storage = Supabase.instance.client.storage.from(petPhotosBucket);
  await storage.uploadBinary(path, bytes, fileOptions: FileOptions(contentType: mimeType));
  return storage.getPublicUrl(path);
}
