import 'album.dart';
import 'formatting.dart';
import 'models/pet.dart';
import 'models/pet_document.dart';
import 'models/treatment.dart';
import 'models/vaccination.dart';

/// What a dog or a cat needs to travel, from the European rules in force since April 2026
/// (delegated regulation 2026/131), and those of the United Kingdom and Switzerland. To be
/// checked again once a year.
///
/// - https://europa.eu/youreurope/citizens/travel/carry/pets-and-other-animals/index_fr.htm
/// - https://www.gov.uk/bring-pet-to-great-britain
/// - https://www.blv.admin.ch/fr/voyager-avec-chien-chat-furet-ue
/// - https://agriculture.gouv.fr/faq-modalites-dimportation-des-animaux-de-compagnie-en-provenance-de-pays-tiers
const travelRulesCheckedOn = 'décembre 2026';

enum Destination {
  france('En France'),
  europe('UE et Suisse'),

  /// Free from a tapeworm that dogs bring back, and which kills people.
  wormFree('Irlande, Finlande, Malte, Norvège'),
  unitedKingdom('Royaume-Uni'),
  elsewhere('Ailleurs');

  const Destination(this.label);

  final String label;

  /// Where the rules are explained, by those who make them. Null at home.
  Uri? get officialPage => switch (this) {
    france => null,
    europe || wormFree => Uri.https(
      'europa.eu',
      '/youreurope/citizens/travel/carry/pets-and-other-animals/index_fr.htm',
    ),
    unitedKingdom => Uri.https('www.gov.uk', '/bring-pet-to-great-britain'),
    elsewhere => Uri.https(
      'agriculture.gouv.fr',
      '/faq-modalites-dimportation-des-animaux-de-compagnie-en-provenance-de-pays-tiers',
    ),
  };
}

enum TravelNeed {
  microchip('Puce électronique'),
  rabies('Vaccin contre la rage'),
  passport('Passeport européen'),
  dewormer('Vermifuge chez le véto'),
  bloodTest('Prise de sang pour le retour');

  const TravelNeed(this.title);

  final String title;
}

enum TravelStatus {
  ready,

  /// Done, but it only counts from a later day.
  waiting,
  missing,

  /// Not something Pawfolio can tell, or not yet the time for it.
  toPlan,
}

/// One of the things to have before leaving.
class TravelStep {
  const TravelStep(this.need, this.status, this.details, {this.from});

  final TravelNeed need;
  final TravelStatus status;
  final String details;

  /// When it starts to count, while [status] is [TravelStatus.waiting].
  final DateTime? from;
}

/// Those the rules are about. A rabbit or a bird depends on each country.
bool canCheckTravel(Pet pet) => !pet.isInMemory && const {'dog', 'cat'}.contains(pet.species);

/// How old a pet has to be for its first rabies vaccine, then how long until it counts.
const _firstShotDays = 12 * 7;
const _shotDelay = 21;

/// What [pet] needs for [destination] on [departure], or today without a date.
List<TravelStep> travelSteps(
  Pet pet, {
  required Destination destination,
  required List<Vaccination> vaccinations,
  required List<Treatment> treatments,
  required List<PetDocument> documents,
  required DateTime now,
  DateTime? departure,
}) {
  final abroad = destination != Destination.france;
  return [
    switch (pet) {
      Pet(microchip: final chip?) => TravelStep(
        TravelNeed.microchip,
        TravelStatus.ready,
        'N° ${microchipLabel(chip)}',
      ),
      Pet(:final tattoo?) when !abroad => TravelStep(
        TravelNeed.microchip,
        TravelStatus.ready,
        'Son tatouage, $tattoo, suffit en France.',
      ),
      // Nobody knows here when it was done: only the oldest ones still count.
      Pet(tattoo: _?) => const TravelStep(
        TravelNeed.microchip,
        TravelStatus.missing,
        "Un tatouage ne suffit pas pour passer une frontière, sauf s'il date d'avant juillet 2011 "
        'et se lit encore. Il lui faut une puce, posée avant le vaccin contre la rage.',
      ),
      _ => TravelStep(
        TravelNeed.microchip,
        TravelStatus.missing,
        abroad
            ? 'Obligatoire, et posée avant le vaccin contre la rage. Note son numéro ici.'
            : 'Obligatoire. Note son numéro ici.',
      ),
    },
    if (abroad)
      _rabies(pet, vaccinations, day: departure ?? now, now: now)
    else
      const TravelStep(
        TravelNeed.rabies,
        TravelStatus.toPlan,
        "Pas obligatoire pour la plupart des chiens et des chats, mais des campings et des "
        'pensions le demandent.',
      ),
    if (abroad)
      passportsIn(documents).isEmpty
          ? const TravelStep(
              TravelNeed.passport,
              TravelStatus.missing,
              "C'est ton véto qui le fait. Ajoute sa photo ici pour l'avoir sous la main.",
            )
          : const TravelStep(
              TravelNeed.passport,
              TravelStatus.ready,
              "Dans ses documents. L'original doit voyager avec lui.",
            ),
    if (pet.species == 'dog' &&
        const {Destination.wormFree, Destination.unitedKingdom}.contains(destination))
      _dewormer(treatments, departure),
    if (destination == Destination.elsewhere)
      const TravelStep(
        TravelNeed.bloodTest,
        TravelStatus.toPlan,
        "Pour rentrer d'un pays où la rage circule. Elle se fait au moins 30 jours après le "
        'vaccin, et de préférence avant de partir : faite sur place, il faut attendre 3 mois '
        'pour rentrer.',
      ),
  ];
}

/// The scans of a passport among [documents], by their name.
List<PetDocument> passportsIn(List<PetDocument> documents) => [
  for (final document in papersIn(documents))
    if (plainText(document.name).contains('passeport')) document,
];

/// Whether a vaccination is against rabies, alone or among others: "CHPPiL + Rage".
bool isAgainstRabies(Vaccination vaccination) =>
    RegExp(r'\b(rage|rabies|rabi[a-z]*|antirabique)\b').hasMatch(plainText(vaccination.name));

DateTime _plus(DateTime date, int days) => DateTime(date.year, date.month, date.day + days);

TravelStep _rabies(
  Pet pet,
  List<Vaccination> vaccinations, {
  required DateTime day,
  required DateTime now,
}) {
  TravelStep step(TravelStatus status, String details, {DateTime? from}) =>
      TravelStep(TravelNeed.rabies, status, details, from: from);

  // Known to the day only then.
  final oldEnough = switch (pet) {
    Pet(:final birthDate?, birthDateApproximate: false) => _plus(birthDate, _firstShotDays),
    _ => null,
  };
  bool isTooEarly(DateTime date) => oldEnough != null && daysUntil(date, now: oldEnough) < 0;

  final all = vaccinations.where(isAgainstRabies).toList()
    ..sort((a, b) => a.dateAdministered.compareTo(b.dateAdministered));
  final shots = all.where((shot) => !isTooEarly(shot.dateAdministered)).toList();
  if (shots.isEmpty) {
    if (isTooEarly(now)) {
      return step(
        TravelStatus.missing,
        'Trop jeune pour le moment : possible à partir du ${dayMonth(oldEnough!)}, puis il faut '
        'attendre 3 semaines.',
      );
    }
    return step(
      TravelStatus.missing,
      all.isEmpty
          ? 'Pas encore noté. Il faut attendre 3 semaines après la première injection.'
          : 'Fait avant ses 12 semaines, il ne compte pas : il est à refaire.',
    );
  }

  final last = shots.last;
  final until = last.nextDueDate;
  // A booster given in time counts at once. The date it was due is forgotten once it is
  // done, and no vaccine lasts less than a year.
  final previous = shots.length > 1 ? shots[shots.length - 2] : null;
  final isBooster =
      previous != null &&
      daysUntil(
            previous.nextDueDate ?? addMonths(previous.dateAdministered, 12),
            now: last.dateAdministered,
          ) >=
          0;
  final from = _plus(last.dateAdministered, isBooster ? 0 : _shotDelay);
  final end = until ?? addMonths(last.dateAdministered, 12);

  if (daysUntil(end, now: day) < 0) {
    if (until == null) {
      return step(
        TravelStatus.missing,
        'Fait le ${shortDate(last.dateAdministered)}. Regarde sur son passeport jusqu’à quand il '
        'est valable, et note cette date comme prochain rappel.',
      );
    }
    return daysUntil(end, now: now) < 0
        ? step(
            TravelStatus.missing,
            "Il n'est plus valable depuis le ${shortDate(end)}. Une fois refait, il faut attendre "
            '3 semaines.',
          )
        : step(
            TravelStatus.missing,
            "Valable jusqu'au ${shortDate(end)} : fais le rappel avant cette date, et il comptera "
            'aussitôt.',
          );
  }
  if (daysUntil(from, now: day) > 0) {
    return step(
      TravelStatus.waiting,
      'Il compte à partir du ${dayMonth(from)}, 3 semaines après avoir été fait.',
      from: from,
    );
  }
  return step(
    TravelStatus.ready,
    until == null
        ? 'Fait le ${shortDate(last.dateAdministered)}.'
        : "Valable jusqu'au ${shortDate(until)}.",
  );
}

/// Between 24 and 120 hours before arriving.
TravelStep _dewormer(List<Treatment> treatments, DateTime? departure) {
  const need = TravelNeed.dewormer;
  if (departure == null) {
    return const TravelStep(
      need,
      TravelStatus.toPlan,
      "Entre 1 et 5 jours avant l'arrivée. Le véto le note dans le passeport, avec l'heure.",
    );
  }
  final (first, last) = (_plus(departure, -5), _plus(departure, -1));
  for (final Treatment(:type, :dateGiven) in treatments) {
    if (type == 'dewormer' &&
        daysUntil(dateGiven, now: first) >= 0 &&
        daysUntil(dateGiven, now: last) <= 0) {
      return TravelStep(
        need,
        TravelStatus.ready,
        "Donné le ${dayMonth(dateGiven)}. Vérifie qu'il est noté dans le passeport, avec l'heure.",
      );
    }
  }
  return TravelStep(
    need,
    TravelStatus.toPlan,
    'Entre le ${dayMonth(first)} et le ${dayMonth(last)}. Le véto le note dans le passeport, '
    "avec l'heure.",
  );
}

/// Where a pet stands, in a few words: what is missing comes first.
({TravelStatus status, String title}) travelVerdict(String petName, List<TravelStep> steps) {
  final missing = steps.where((step) => step.status == TravelStatus.missing).length;
  if (missing > 0) {
    return (
      status: TravelStatus.missing,
      title: missing == 1 ? 'Il manque une chose' : 'Il manque $missing choses',
    );
  }
  final from = steps.map((step) => step.from).nonNulls.firstOrNull;
  if (from != null) {
    return (status: TravelStatus.waiting, title: 'Pas avant le ${dayMonth(from)}');
  }
  final toPlan = steps
      .where((step) => step.status == TravelStatus.toPlan && step.need != TravelNeed.rabies)
      .firstOrNull;
  return toPlan == null
      ? (status: TravelStatus.ready, title: 'Tout est prêt pour $petName')
      : (
          status: TravelStatus.toPlan,
          title: 'Reste à prévoir : ${toPlan.need.title.toLowerCase()}',
        );
}
