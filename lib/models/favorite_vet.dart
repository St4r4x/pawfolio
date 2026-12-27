import '../vets/vet_clinic.dart';

/// A clinic the user goes to. A copy of the search result, which they can
/// correct and complete, or a clinic they added by hand.
class FavoriteVet {
  const FavoriteVet({
    required this.id,
    required this.clinic,
    this.isMain = false,
    this.hoursSeenOn,
  });

  final String id;
  final VetClinic clinic;

  /// The one offered first. Changed on its own, with [FavoriteVetsRepository.setMain].
  final bool isMain;

  /// When a search last found the clinic with its opening hours. They grow old: whoever
  /// reads them must know.
  final DateTime? hoursSeenOn;

  FavoriteVet _as({required bool isMain}) =>
      FavoriteVet(id: id, clinic: clinic, isMain: isMain, hoursSeenOn: hoursSeenOn);

  factory FavoriteVet.fromJson(Map<String, dynamic> json) => FavoriteVet(
    id: json['id'] as String,
    isMain: json['is_main'] as bool? ?? false,
    hoursSeenOn: switch (json['hours_seen_on']) {
      final String date => DateTime.parse(date),
      _ => null,
    },
    clinic: VetClinic(
      id: json['place_id'] as String,
      name: json['name'] as String,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      address: json['address'] as String?,
      phone: json['phone'] as String?,
      onCallPhone: json['on_call_phone'] as String?,
      website: websiteIn(json['website'] as String?),
      hours: json['opening_hours'] as String?,
      takesEmergencies: json['takes_emergencies'] as bool? ?? false,
    ),
  );
}

/// [vets] without the clinics that two people of a household have each added, the main
/// one first. The copy whose id is [keep] is the one that stays.
List<FavoriteVet> onePerClinic(List<FavoriteVet> vets, {String? keep}) {
  final byClinic = <String, FavoriteVet>{};
  for (final vet in vets) {
    if (vet.id == keep) {
      byClinic[vet.clinic.id] = vet;
    } else {
      byClinic.putIfAbsent(vet.clinic.id, () => vet);
    }
  }
  // There can be two for a while, each chosen before sharing.
  final main = vets.where((vet) => vet.isMain).firstOrNull?.clinic.id;
  return [
    if (byClinic.remove(main) case final vet?)
      vet._as(isMain: true),
    for (final vet in byClinic.values) vet._as(isMain: false),
  ];
}
