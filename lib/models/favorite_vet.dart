import '../vets/vet_clinic.dart';

/// A clinic the user goes to. A copy of the search result, which they can
/// correct and complete, or a clinic they added by hand.
class FavoriteVet {
  const FavoriteVet({required this.id, required this.clinic});

  final String id;
  final VetClinic clinic;

  factory FavoriteVet.fromJson(Map<String, dynamic> json) => FavoriteVet(
    id: json['id'] as String,
    clinic: VetClinic(
      id: json['place_id'] as String,
      name: json['name'] as String,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      address: json['address'] as String?,
      phone: json['phone'] as String?,
    ),
  );
}

/// [vets] without the clinics that two people of a household have each added.
/// The copy whose id is [keep] is the one that stays.
List<FavoriteVet> onePerClinic(List<FavoriteVet> vets, {String? keep}) {
  final byClinic = <String, FavoriteVet>{};
  for (final vet in vets) {
    if (vet.id == keep) {
      byClinic[vet.clinic.id] = vet;
    } else {
      byClinic.putIfAbsent(vet.clinic.id, () => vet);
    }
  }
  return byClinic.values.toList();
}
