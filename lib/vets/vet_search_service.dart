import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import 'geocoding_service.dart';
import 'vet_clinic.dart';

/// Finds veterinary clinics near a point by combining OpenStreetMap's
/// Overpass API with France's official business registry (SIRENE, via
/// data.gouv.fr's "recherche d'entreprises" API, filtered to NAF code
/// 75.00Z). OSM coverage depends on volunteer mapping and misses many
/// clinics; SIRENE is the exhaustive official list but only supports
/// filtering by postcode, not by radius, so results are reverse-geocoded
/// and re-filtered client-side. Both sources are queried in parallel and
/// each never throws: any miss, error, or timeout resolves to an empty
/// list so a failure in one source never hides results from the other.
class VetSearchService {
  VetSearchService({http.Client? client, this.timeout = const Duration(seconds: 8)})
      : _client = client ?? http.Client(),
        _geocodingService = GeocodingService(client: client);

  final http.Client _client;
  final GeocodingService _geocodingService;
  final Duration timeout;

  /// SIRENE establishments within this distance of an already-found clinic
  /// are assumed to be the same physical place and dropped. One is at the door, the
  /// other often in the middle of the building.
  static const _duplicateRadiusMeters = 50;

  /// How far to look, in meters. Further only when there is [_enough] no closer: in the
  /// countryside, the next clinic can be two towns away.
  static const _radiuses = [5000, 20000];
  static const _enough = 5;

  Future<List<VetClinic>> nearby(LatLng center) async {
    final sirene = _searchSirene(center);
    var clinics = const <VetClinic>[];
    for (final radius in _radiuses) {
      final osm = await _searchOverpass(center, radius);
      clinics = _merge(center, radius, osm ?? clinics, await sirene);
      // Without an answer, asking for more would only make the user wait longer.
      if (osm == null || clinics.length >= _enough) break;
    }
    return clinics;
  }

  /// Every clinic of both sources, the closest first.
  List<VetClinic> _merge(
    LatLng center,
    int radiusMeters,
    List<VetClinic> osmClinics,
    List<VetClinic> allSireneClinics,
  ) {
    // Overpass already bounds its results server-side via the `around:radiusMeters`
    // query; SIRENE is filtered by postcode instead, so it needs the same bound
    // applied client-side.
    final sireneClinics = allSireneClinics.where(
      (clinic) => clinic.distanceMetersFrom(center) <= radiusMeters,
    );

    final merged = [...osmClinics];
    for (final clinic in sireneClinics) {
      final isDuplicate = osmClinics.any(
        (existing) => clinic.distanceMetersFrom(existing.position!) < _duplicateRadiusMeters,
      );
      if (!isDuplicate) merged.add(clinic);
    }

    final withDistance =
        merged.map((clinic) => (clinic: clinic, distance: clinic.distanceMetersFrom(center))).toList()
          ..sort((a, b) => a.distance.compareTo(b.distance));
    return [for (final entry in withDistance) entry.clinic];
  }

  /// Null without an answer, as opposed to no clinic.
  Future<List<VetClinic>?> _searchOverpass(LatLng center, int radiusMeters) async {
    // A clinic is drawn as a point or as its building (a way, or a relation), which "center"
    // turns into a point.
    final query =
        '[out:json][timeout:10];'
        'nwr[amenity=veterinary](around:$radiusMeters,${center.latitude},${center.longitude});'
        'out center;';
    final uri = Uri.https('overpass-api.de', '/api/interpreter', {'data': query});
    try {
      final response = await _client.get(uri).timeout(timeout);
      if (response.statusCode != 200) return null;
      final elements = (jsonDecode(response.body) as Map<String, dynamic>)['elements'] as List<dynamic>?;
      if (elements == null) return null;
      return [for (final e in elements) VetClinic.fromOverpassElement(e as Map<String, dynamic>)];
    } catch (_) {
      return null;
    }
  }

  Future<List<VetClinic>> _searchSirene(LatLng center) async {
    try {
      final postcode = await _geocodingService.reverseGeocode(center);
      if (postcode == null) return const [];
      final uri = Uri.https('recherche-entreprises.api.gouv.fr', '/search', {
        'code_postal': postcode,
        'activite_principale': '75.00Z',
        'etat_administratif': 'A',
        'per_page': '25',
        'limite_matching_etablissements': '25',
      });
      final response = await _client.get(uri).timeout(timeout);
      if (response.statusCode != 200) return const [];
      final results = (jsonDecode(response.body) as Map<String, dynamic>)['results'] as List<dynamic>?;
      if (results == null) return const [];

      final clinics = <VetClinic>[];
      for (final company in results.cast<Map<String, dynamic>>()) {
        final fallbackName = company['nom_complet'] as String? ?? 'Vétérinaire';
        final etablissements = company['matching_etablissements'] as List<dynamic>? ?? const [];
        for (final etab in etablissements.cast<Map<String, dynamic>>()) {
          if (etab['latitude'] == null || etab['longitude'] == null) continue;
          final activite = etab['activite_principale'] as String?;
          if (activite != null && activite != '75.00Z') continue;
          clinics.add(VetClinic.fromSireneEtablissement(etab, fallbackName: fallbackName));
        }
      }
      return clinics;
    } catch (_) {
      return const [];
    }
  }
}
