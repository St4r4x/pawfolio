import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/models/favorite_vet.dart';
import 'package:pawfolio/vets/vet_clinic.dart';

FavoriteVet _vet(String id, String placeId, {bool isMain = false}) => FavoriteVet(
  id: id,
  isMain: isMain,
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
      'on_call_phone': '06 00 00 00 00',
      'latitude': null,
      'longitude': null,
    });
    expect(vet.clinic.position, isNull);
    expect(vet.clinic.onCallPhone, '06 00 00 00 00');
    expect((vet.clinic.saysWhen, vet.hoursSeenOn), (false, null));
  });

  test('a clinic added by two people of a household shows once', () {
    final vets = [_vet('a', 'lilas'), _vet('b', 'parc'), _vet('c', 'lilas')];

    expect(onePerClinic(vets).map((vet) => vet.id), ['a', 'b']);
    // The copy a visit points to is the one that must be found.
    expect(onePerClinic(vets, keep: 'c').map((vet) => vet.id), ['c', 'b']);
  });

  test('the opening hours stay with their date, main clinic or not', () {
    final vet = FavoriteVet.fromJson({
      'id': 'a',
      'place_id': 'node/1',
      'name': 'Clinique',
      'opening_hours': 'Mo-Fr 08:30-19:00',
      'takes_emergencies': true,
      'hours_seen_on': '2026-12-12',
    });
    for (final shown in [vet, ...onePerClinic([vet])]) {
      expect(shown.clinic.hours, 'Mo-Fr 08:30-19:00');
      expect(shown.clinic.takesEmergencies, isTrue);
      expect(shown.hoursSeenOn, DateTime(2026, 12, 12));
    }
  });

  test('the main clinic comes first, whoever chose it, and there is only one', () {
    List<(String, bool)> shown(List<FavoriteVet> vets, {String? keep}) => [
      for (final vet in onePerClinic(vets, keep: keep)) (vet.id, vet.isMain),
    ];

    final vets = [_vet('a', 'lilas'), _vet('b', 'parc'), _vet('c', 'parc', isMain: true)];
    expect(shown(vets), [('b', true), ('a', false)]);
    expect(shown(vets, keep: 'c'), [('c', true), ('a', false)]);
    // Each had their own before sharing.
    expect(shown([_vet('a', 'lilas', isMain: true), _vet('b', 'parc', isMain: true)]), [
      ('a', true),
      ('b', false),
    ]);
  });
}
