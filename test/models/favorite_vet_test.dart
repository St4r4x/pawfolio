import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/models/favorite_vet.dart';
import 'package:pawfolio/vets/vet_clinic.dart';

FavoriteVet _vet(String id, String placeId) => FavoriteVet(
  id: id,
  clinic: VetClinic(id: placeId, name: placeId, latitude: 0, longitude: 0),
);

void main() {
  test('a clinic added by hand has no position', () {
    final vet = FavoriteVet.fromJson({
      'id': 'a',
      'place_id': 'manual/1',
      'name': 'Clinique',
      'address': null,
      'phone': null,
      'latitude': null,
      'longitude': null,
    });
    expect(vet.clinic.position, isNull);
  });

  test('a clinic added by two people of a household shows once', () {
    final vets = [_vet('a', 'lilas'), _vet('b', 'parc'), _vet('c', 'lilas')];

    expect(onePerClinic(vets).map((vet) => vet.id), ['a', 'b']);
    // The copy a visit points to is the one that must be found.
    expect(onePerClinic(vets, keep: 'c').map((vet) => vet.id), ['c', 'b']);
  });
}
