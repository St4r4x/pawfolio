import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:pawfolio/vets/vet_clinic.dart';

void main() {
  test('fromOverpassElement parses name, address, and coordinates', () {
    final clinic = VetClinic.fromOverpassElement({
      'type': 'node',
      'id': 123456789,
      'lat': 48.8566,
      'lon': 2.3522,
      'tags': {
        'amenity': 'veterinary',
        'name': 'Clinique Vétérinaire du Parc',
        'addr:housenumber': '12',
        'addr:street': 'Rue de la Paix',
        'addr:city': 'Paris',
      },
    });

    expect(clinic.id, 'node/123456789');
    expect(clinic.name, 'Clinique Vétérinaire du Parc');
    expect(clinic.latitude, 48.8566);
    expect(clinic.longitude, 2.3522);
    expect(clinic.address, '12 Rue de la Paix Paris');
  });

  test('fromOverpassElement places a building at its center', () {
    final clinic = VetClinic.fromOverpassElement({
      'type': 'way',
      'id': 7,
      'center': {'lat': 48.85, 'lon': 2.35},
      'nodes': [1, 2, 3],
      'tags': {'name': 'Clinique du Pont'},
    });

    expect(clinic.id, 'way/7');
    expect((clinic.latitude, clinic.longitude), (48.85, 2.35));
  });

  test('fromOverpassElement falls back to a generic name and null address when tags are missing', () {
    final clinic = VetClinic.fromOverpassElement({
      'type': 'node',
      'id': 42,
      'lat': 1.0,
      'lon': 2.0,
      'tags': <String, dynamic>{},
    });

    expect(clinic.name, 'Vétérinaire');
    expect(clinic.address, isNull);
  });

  test('fromOverpassElement handles a missing tags key entirely', () {
    final clinic = VetClinic.fromOverpassElement({'type': 'node', 'id': 1, 'lat': 0.0, 'lon': 0.0});
    expect(clinic.name, 'Vétérinaire');
  });

  test('its site comes from any of the places it is written in', () {
    String? websiteOf(Map<String, String> tags) => VetClinic.fromOverpassElement({
      'type': 'node',
      'id': 1,
      'lat': 0.0,
      'lon': 0.0,
      'tags': tags,
    }).website;
    expect(websiteOf({'website': 'https://parc.fr/'}), 'https://parc.fr/');
    expect(websiteOf({'contact:website': 'http://parc.fr'}), 'http://parc.fr');
    expect(websiteOf({'url': 'www.parc.fr;https://autre.fr'}), 'https://www.parc.fr');
    expect(websiteOf({}), isNull);
  });

  test('only what opens as a site is taken for one', () {
    for (final (typed, link) in [
      ('clinique-du-parc.fr', 'https://clinique-du-parc.fr'),
      (' Clinique-du-Parc.FR/rdv ', 'https://clinique-du-parc.fr/rdv'),
      ('https://www.doctolib.fr/veterinaire/lyon/a?b=1', 'https://www.doctolib.fr/veterinaire/lyon/a?b=1'),
    ]) {
      expect(websiteIn(typed), link, reason: typed);
    }
    for (final wrong in [
      null,
      '',
      'parc',
      'non',
      'le site du parc',
      'javascript:alert(1)',
      'tel://0612345678',
      'https://',
      'https://moi:secret@parc.fr',
      'contact@parc.fr',
      'https://parc.fr/${'a' * 500}',
    ]) {
      expect(websiteIn(wrong), isNull, reason: '$wrong');
    }
    expect(websiteLabel('https://www.parc.fr/rdv'), 'parc.fr');
  });

  test('distanceMetersFrom computes the distance to a known point', () {
    // Eiffel Tower to Arc de Triomphe, ~3.2km apart.
    const clinic = VetClinic(id: 'node/1', name: 'Test', latitude: 48.8738, longitude: 2.2950);
    final distance = clinic.distanceMetersFrom(const LatLng(48.8584, 2.2945));
    expect(distance, greaterThan(1500));
    expect(distance, lessThan(1800));
  });

  test('formattedDistanceFrom shows meters under 1km and km with one decimal above', () {
    const near = VetClinic(id: 'node/1', name: 'Near', latitude: 48.8566, longitude: 2.3522);
    const far = VetClinic(id: 'node/2', name: 'Far', latitude: 48.8738, longitude: 2.2950);
    final origin = const LatLng(48.8566, 2.3522);

    expect(near.formattedDistanceFrom(origin), '0 m');
    expect(far.formattedDistanceFrom(origin), endsWith(' km'));
  });

  test('fromSireneEtablissement prefers the enseigne as the name', () {
    final clinic = VetClinic.fromSireneEtablissement({
      'siret': '48748185500012',
      'adresse': '15 RUE LA BOETIE 75008 PARIS',
      'latitude': '48.873989063',
      'longitude': '2.3176677422',
      'liste_enseignes': ['CLINIQUE VETERINAIRE LA BOETIE'],
      'nom_commercial': null,
    }, fallbackName: 'FAMILYVETS');

    expect(clinic.id, 'siret/48748185500012');
    expect(clinic.name, 'CLINIQUE VETERINAIRE LA BOETIE');
    expect(clinic.latitude, 48.873989063);
    expect(clinic.longitude, 2.3176677422);
    expect(clinic.address, '15 RUE LA BOETIE 75008 PARIS');
  });

  test('fromSireneEtablissement falls back to nom_commercial when there is no enseigne', () {
    final clinic = VetClinic.fromSireneEtablissement({
      'siret': '1',
      'adresse': null,
      'latitude': '1.0',
      'longitude': '2.0',
      'liste_enseignes': null,
      'nom_commercial': 'Clinique du Chat Botté',
    }, fallbackName: 'FAMILYVETS');

    expect(clinic.name, 'Clinique du Chat Botté');
    expect(clinic.address, isNull);
  });

  test('fromSireneEtablissement falls back to the legal-unit name when no enseigne or nom_commercial', () {
    final clinic = VetClinic.fromSireneEtablissement({
      'siret': '1',
      'latitude': '1.0',
      'longitude': '2.0',
    }, fallbackName: 'FAMILYVETS');

    expect(clinic.name, 'FAMILYVETS');
  });

  test('the phone number comes from either OpenStreetMap tag, one number only', () {
    VetClinic clinic(Map<String, String> tags) =>
        VetClinic.fromOverpassElement({'type': 'node', 'id': 1, 'lat': 48.5, 'lon': 2.25, 'tags': tags});

    expect(clinic({'phone': '+33 1 42 00 00 00;+33 6 00 00 00 00'}).phone, '+33 1 42 00 00 00');
    expect(clinic({'contact:phone': '01 42 00 00 00'}).phone, '01 42 00 00 00');
    expect(clinic({}).phone, isNull);
    expect(clinic({}).callLink, isNull);
  });

  test('links to the dialer and to directions', () {
    const clinic = VetClinic(
      id: 'node/1',
      name: 'Clinique',
      latitude: 48.5,
      longitude: 2.25,
      phone: '+33 (1) 42.00-00 00',
    );
    expect('${clinic.callLink}', 'tel:+33142000000');
    expect(
      '${clinic.directionsLink}',
      'https://www.google.com/maps/dir/?api=1&destination=48.5%2C2.25',
    );
  });

  test('without a position, directions go to the address, if there is one', () {
    const clinic = VetClinic(id: 'manual/1', name: 'Clinique', address: '3 rue Haute, Lyon');
    expect(clinic.directionsLink!.queryParameters['destination'], '3 rue Haute, Lyon');
    expect(const VetClinic(id: 'manual/1', name: 'Clinique').directionsLink, isNull);
  });

  test('a French phone number is shown in pairs, any other as it is', () {
    expect(phoneLabel('0472000000'), '04 72 00 00 00');
    expect(phoneLabel('04.72.00.00.00'), '04 72 00 00 00');
    expect(phoneLabel('04 72 00 00 00'), '04 72 00 00 00');
    expect(phoneLabel('+33 4 72 00 00 00'), '+33 4 72 00 00 00');
    expect(phoneLabel('3115'), '3115');
  });
}
