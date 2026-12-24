const petPhotosBucket = 'pet-photos';

/// The path inside [petPhotosBucket] behind a pet's public photo URL, or null
/// when [photoUrl] is null or doesn't point to that bucket.
String? petPhotoPath(String? photoUrl) {
  if (photoUrl == null) return null;
  final segments = Uri.parse(photoUrl).pathSegments;
  final bucketIndex = segments.indexOf(petPhotosBucket);
  if (bucketIndex == -1 || bucketIndex == segments.length - 1) return null;
  return segments.sublist(bucketIndex + 1).join('/');
}
