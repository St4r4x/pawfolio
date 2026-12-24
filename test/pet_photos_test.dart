import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/pet_photos.dart';

void main() {
  test('extracts the storage path from a public photo URL', () {
    expect(
      petPhotoPath('https://x.supabase.co/storage/v1/object/public/pet-photos/user-1/1724.jpg'),
      'user-1/1724.jpg',
    );
  });

  test('returns null without a photo or for a URL outside the bucket', () {
    expect(petPhotoPath(null), isNull);
    expect(petPhotoPath('https://example.com/rex.jpg'), isNull);
    expect(petPhotoPath('https://x.supabase.co/storage/v1/object/public/pet-photos'), isNull);
  });
}
