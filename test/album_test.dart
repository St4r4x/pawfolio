import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/album.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/models/pet_document.dart';

PetDocument _photo(DateTime? takenOn, {DateTime? addedOn, String? name}) => PetDocument(
  id: name ?? '$takenOn',
  petId: 'p1',
  name: name ?? 'Photo',
  path: 'u1/p1/1.jpg',
  mimeType: 'image/jpeg',
  createdAt: addedOn ?? DateTime(2026, 12, 24),
  takenOn: takenOn,
);

void main() {
  test('photos and papers do not mix, and the album starts with the latest', () {
    final documents = [
      _photo(DateTime(2026, 3, 1)),
      _photo(null, name: 'Ordonnance'),
      _photo(DateTime(2026, 7, 1), addedOn: DateTime(2026, 8), name: 'first'),
      _photo(DateTime(2026, 7, 1), addedOn: DateTime(2026, 9), name: 'second'),
    ];

    expect(papersIn(documents).map((it) => it.name), ['Ordonnance']);
    expect(albumIn(documents).map((it) => it.name), ['second', 'first', 'Photo']);
  });

  test('says how old it was, when that means something', () {
    final rex = Pet(
      id: 'p1',
      ownerId: 'u1',
      name: 'Rex',
      species: 'dog',
      birthDate: DateTime(2021, 9, 14),
      diedOn: DateTime(2026, 10, 1),
    );

    expect(ageOn(DateTime(2021, 12, 20), rex), '3\u00A0mois');
    expect(ageOn(DateTime(2026, 9, 14), rex), '5\u00A0ans');
    // Its mother, its grave, and a pet nobody knows the age of.
    expect(ageOn(DateTime(2021, 8, 1), rex), isNull);
    expect(ageOn(DateTime(2026, 11, 1), rex), isNull);
    expect(
      ageOn(
        DateTime(2026, 9, 14),
        const Pet(id: 'p2', ownerId: 'u1', name: 'Mia', species: 'cat'),
      ),
      isNull,
    );
  });

  test('compares the first and the last photo once it had time to change', () {
    final album = [_photo(DateTime(2026, 7, 1)), _photo(DateTime(2026, 6, 1))];
    expect(thenAndNow(album)?.then.takenOn, DateTime(2026, 6, 1));
    expect(thenAndNow(album)?.now.takenOn, DateTime(2026, 7, 1));

    expect(thenAndNow([]), isNull);
    expect(thenAndNow([album.first]), isNull);
    expect(thenAndNow([_photo(DateTime(2026, 7, 1)), _photo(DateTime(2026, 6, 3))]), isNull);
  });

  test('photos taken close together make way for the others', () {
    List<int> monthsOf(List<PetDocument> photos) => [
      for (final photo in photos) photo.takenOn!.month,
    ];
    final album = [
      _photo(DateTime(2026, 12, 20)),
      _photo(DateTime(2026, 12, 6)),
      _photo(DateTime(2026, 10, 18)),
      _photo(DateTime(2026, 7, 14)),
      _photo(DateTime(2026, 7, 13)),
      _photo(DateTime(2026, 7, 12)),
      _photo(DateTime(2026, 4, 5)),
    ];

    expect(monthsOf(spreadOver(album, 4)), [12, 10, 7, 4]);
    expect(monthsOf(spreadOver(album.sublist(0, 3), 4)), [12, 12, 10]);
    expect(monthsOf(spreadOver(album, 2)), [12, 4]);
    expect(spreadOver([], 4), isEmpty);
  });

  test('a photo is called by its day until someone writes something about it', () {
    final day = DateTime(2026, 7, 14);
    PetDocument called(String name) => _photo(day, name: name);

    expect(PetDocument.nameOfPhoto(day), 'Photo du 14 juil. 2026');
    expect(called(PetDocument.nameOfPhoto(day)).caption, isNull);
    expect(called(PetDocument.nameOfPhoto(day, caption: 'À la mer')).caption, 'À la mer');
    // A paper has a name, not a caption.
    expect(_photo(null, name: 'Ordonnance').caption, isNull);
  });
}
