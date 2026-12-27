import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../documents.dart';
import '../pet_photos.dart';
import '../photo_details.dart';

/// Asks for a photo from the camera or the gallery. Null if the user gave up.
typedef PetPhotoPicker = Future<Uint8List?> Function(ImageSource source);

/// A photo that was already sent, to crop it.
typedef PetPhotoLoader = Future<Uint8List> Function(String url);

/// Sends a photo to the `pet-photos` bucket, and returns its public URL.
///
/// It goes to the folder of [ownerId], the pet's owner: the user, unless told otherwise.
typedef PetPhotoUploader = Future<String> Function(Uint8List photo, {String? ownerId});

final petPhotoPickerProvider = Provider<PetPhotoPicker>((ref) => _pick);
final petPhotoLoaderProvider = Provider<PetPhotoLoader>((ref) => _load);
final petPhotoUploaderProvider = Provider<PetPhotoUploader>((ref) => _upload);

Future<Uint8List?> _pick(ImageSource source) async {
  final picked = await ImagePicker().pickImage(
    source: source,
    imageQuality: 90,
    // More than what is kept: only a part of it may be. See [croppedPhoto].
    maxWidth: 2048,
    maxHeight: 2048,
  );
  return picked?.readAsBytes();
}

Future<Uint8List> _load(String url) async {
  final response = await http.get(Uri.parse(url));
  if (response.statusCode == 200) return response.bodyBytes;
  throw http.ClientException('No photo: ${response.statusCode}', Uri.parse(url));
}

Future<String> _upload(Uint8List photo, {String? ownerId}) async {
  // One that couldn't be cropped still says where it was taken.
  final bytes = withoutPhotoDetails(photo);
  // Told from the content: a browser that makes a photo smaller may also change its format,
  // and still call it by the old one.
  final mimeType = DocumentType.of(bytes)?.mimeType ?? 'image/jpeg';
  final ext = mimeType == 'image/png' ? 'png' : 'jpg';
  final folder = ownerId ?? Supabase.instance.client.auth.currentUser!.id;
  final path = '$folder/${DateTime.now().millisecondsSinceEpoch}.$ext';

  final storage = Supabase.instance.client.storage.from(petPhotosBucket);
  await storage.uploadBinary(path, bytes, fileOptions: FileOptions(contentType: mimeType));
  return storage.getPublicUrl(path);
}
