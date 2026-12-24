import '../vets/vet_clinic.dart';

/// A clinic the user goes to. A copy of the search result, which they can
/// correct and complete.
class FavoriteVet {
  const FavoriteVet({required this.id, required this.clinic});

  final String id;
  final VetClinic clinic;

  factory FavoriteVet.fromJson(Map<String, dynamic> json) => FavoriteVet(
    id: json['id'] as String,
    clinic: VetClinic(
      id: json['place_id'] as String,
      name: json['name'] as String,
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      address: json['address'] as String?,
      phone: json['phone'] as String?,
    ),
  );
}
