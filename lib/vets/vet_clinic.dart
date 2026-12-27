import 'package:latlong2/latlong.dart';

/// Opens the dialer on [phone], without calling.
Uri phoneLink(String phone) =>
    Uri(scheme: 'tel', path: phone.replaceAll(RegExp(r'[^\d+]'), ''));

/// [phone] in pairs when it is a French number, to read it out or type it elsewhere.
String phoneLabel(String phone) {
  final digits = phone.replaceAll(RegExp(r'[\s.-]'), '');
  if (!RegExp(r'^0\d{9}$').hasMatch(digits)) return phone;
  return [for (var i = 0; i < 10; i += 2) digits.substring(i, i + 2)].join(' ');
}

/// [text] as a link that opens, "https://clinique-du-parc.fr". Null when it isn't the address
/// of a site: both search results and people write all sorts of things.
String? websiteIn(String? text) {
  // Several of them are separated by semicolons.
  final typed = text?.split(';').first.trim() ?? '';
  if (typed.isEmpty) return null;
  final link = Uri.tryParse(typed.contains('://') ? typed : 'https://$typed');
  final isSite =
      link != null &&
      (link.isScheme('https') || link.isScheme('http')) &&
      link.userInfo.isEmpty &&
      RegExp(r'^[^\s.]+(\.[^\s.]+)+$').hasMatch(link.host);
  final website = '$link';
  return isSite && website.length <= 500 ? website : null;
}

/// "clinique-du-parc.fr", from its link.
String websiteLabel(String website) => Uri.parse(website).host.replaceFirst('www.', '');

class VetClinic {
  const VetClinic({
    required this.id,
    required this.name,
    this.latitude,
    this.longitude,
    this.address,
    this.phone,
    this.onCallPhone,
    this.website,
    this.hours,
    this.takesEmergencies = false,
  });

  final String id;
  final String name;

  /// Null for a clinic added by hand. A search always gives one.
  final double? latitude;
  final double? longitude;
  final String? address;
  final String? phone;

  /// Whom to call when it is closed. Never comes from a search: noted on a favorite.
  final String? onCallPhone;

  /// A link, checked by [websiteIn].
  final String? website;

  /// In OpenStreetMap's own format, see opening_hours.dart. Like [takesEmergencies], only
  /// ever comes from a search.
  final String? hours;
  final bool takesEmergencies;

  /// Whether the search said when to go. Not all sources do.
  bool get saysWhen => hours != null || takesEmergencies;

  factory VetClinic.fromOverpassElement(Map<String, dynamic> element) {
    final tags = element['tags'] as Map<String, dynamic>? ?? const {};
    // A building has no coordinates of its own, only a center.
    final place = element['center'] as Map<String, dynamic>? ?? element;
    final addressParts = [
      tags['addr:housenumber'],
      tags['addr:street'],
      tags['addr:city'],
    ].whereType<String>().toList();

    return VetClinic(
      id: '${element['type']}/${element['id']}',
      name: tags['name'] as String? ?? 'Vétérinaire',
      latitude: (place['lat'] as num).toDouble(),
      longitude: (place['lon'] as num).toDouble(),
      address: addressParts.isEmpty ? null : addressParts.join(' '),
      phone: switch (tags['phone'] ?? tags['contact:phone']) {
        // Several numbers are separated by semicolons.
        final String phones => phones.split(';').first.trim(),
        _ => null,
      },
      website: websiteIn(
        (tags['website'] ?? tags['contact:website'] ?? tags['url']) as String?,
      ),
      hours: tags['opening_hours'] as String?,
      takesEmergencies: tags['emergency'] == 'yes',
    );
  }

  factory VetClinic.fromSireneEtablissement(Map<String, dynamic> etablissement, {required String fallbackName}) {
    final enseignes = (etablissement['liste_enseignes'] as List<dynamic>?)?.whereType<String>();
    final name =
        (enseignes?.isNotEmpty ?? false)
            ? enseignes!.first
            : etablissement['nom_commercial'] as String? ?? fallbackName;

    return VetClinic(
      id: 'siret/${etablissement['siret']}',
      name: name,
      latitude: double.parse(etablissement['latitude'] as String),
      longitude: double.parse(etablissement['longitude'] as String),
      address: etablissement['adresse'] as String?,
    );
  }

  /// Null without a phone number.
  Uri? get callLink => phone == null ? null : phoneLink(phone!);

  LatLng? get position => switch ((latitude, longitude)) {
    (final latitude?, final longitude?) => LatLng(latitude, longitude),
    _ => null,
  };

  /// Opens the way there in the maps app, or in the browser without one. Null
  /// without a place to go to.
  Uri? get directionsLink => switch (position == null ? address : '$latitude,$longitude') {
    final destination? => Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination': destination,
    }),
    null => null,
  };

  double distanceMetersFrom(LatLng origin) => const Distance().distance(origin, position!);

  String formattedDistanceFrom(LatLng origin) {
    final meters = distanceMetersFrom(origin);
    if (meters < 1000) return '${meters.round()} m';
    return '${(meters / 1000).toStringAsFixed(1).replaceAll('.', ',')} km';
  }
}
