import 'data/emergency_numbers.dart';
import 'formatting.dart';
import 'models/favorite_vet.dart';
import 'vets/opening_hours.dart';
import 'vets/vet_clinic.dart';

/// Someone to call when a pet is in danger.
class EmergencyCall {
  const EmergencyCall({
    required this.who,
    required this.phone,
    required this.headline,
    this.context,
    this.hint,
  });

  /// As the name of a line: "Son numéro de garde".
  final String who;
  final String phone;

  /// What to do, when it is the one to call first: "Appelle son numéro de garde".
  final String headline;

  /// Why this one: the clinic, and whether it is open.
  final String? context;

  /// What to know before calling.
  final String? hint;
}

/// The vet to call and to go to: the main one, or the first that can be reached.
FavoriteVet? emergencyVet(List<FavoriteVet> vets) {
  final own = onePerClinic(vets);
  return own.where((vet) => vet.clinic.phone != null || vet.clinic.onCallPhone != null).firstOrNull ??
      own.firstOrNull;
}

/// The user's vets other than [emergencyVet].
List<FavoriteVet> otherVets(List<FavoriteVet> vets) {
  final first = emergencyVet(vets)?.clinic.id;
  return [
    for (final vet in onePerClinic(vets))
      if (vet.clinic.id != first) vet,
  ];
}

/// Whom to call at that time, the right one first. In a panic nobody compares: a closed
/// clinic gives way to its number for emergencies, when it is known.
///
/// Its opening hours may have changed, though, so its own number is never far.
List<EmergencyCall> emergencyCalls(FavoriteVet? vet, DateTime now) {
  final clinic = vet?.clinic;
  final opening = openingAt(clinic?.hours, now);
  final about = clinic == null
      ? null
      : [
          [clinic.name, if (opening != null) uncapitalized(opening.label)].join(' · '),
          if (clinic.takesEmergencies) 'Prend les urgences',
          if (opening != null)
            if (vet?.hoursSeenOn case final day?) "D'après ses horaires vus le ${shortDate(day)}",
        ].join('\n');
  final own = switch (clinic) {
    VetClinic(:final phone?, :final name, :final onCallPhone) => EmergencyCall(
      who: name,
      phone: phone,
      headline: 'Appelle ton véto',
      context: about,
      hint: opening?.isOpen == true || onCallPhone != null
          ? null
          : 'Fermé ? Appelle quand même : son répondeur dit souvent qui est de garde. Une fois '
                'connu, ce numéro se note dans la fiche de ton véto.',
    ),
    _ => null,
  };
  final onCall = switch (clinic?.onCallPhone) {
    final phone? => EmergencyCall(
      who: 'Son numéro de garde',
      phone: phone,
      headline: 'Appelle son numéro de garde',
      context: about,
    ),
    null => null,
  };
  final onDuty = EmergencyCall(
    who: 'Véto de garde',
    phone: onCallVets.phone,
    headline: 'Appelle le véto de garde',
    hint: onCallVets.details.join(' '),
  );
  final closed = opening != null && !opening.isOpen;
  return [
    if (closed && onCall != null) ...[onCall, onDuty, ?own] else ...[?own, ?onCall, onDuty],
  ];
}
