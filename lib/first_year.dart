import 'formatting.dart';
import 'models/pet.dart';
import 'models/treatment.dart';
import 'models/vaccination.dart';
import 'models/vet_visit.dart';

/// What matters in the first year of a dog or a cat, from what is already in its record. To
/// be compared with its sources once a year:
///
/// - vaccines, the WSAVA: a first dose at 6 to 8 weeks, then one every 2 to 4 weeks until 16
///   weeks or older, and one more at 26 weeks or older rather than at a year.
///   https://wsava.org/global-guidelines/vaccination-guidelines/
/// - worms, ESCCAP: from 2 weeks for a puppy and 3 for a kitten, then once a month until 6
///   months. Its latest guides only say so of those that often go out: hence "souvent".
///   https://www.esccap.fr/nos-recommandations-contre-les-parasites/
/// - identification, the law: before 4 months for a dog and 7 for a cat, and before being sold
///   or given away. https://agriculture.gouv.fr/lidentification-des-animaux-de-compagnie-une-obligation-legale-qui-les-protege
/// - neutering: a cat can be in heat from its fourth month, for the same ministry
///   (https://agriculture.gouv.fr/la-sterilisation-des-chats-un-acte-de-protection). For a dog
///   it depends on its size, for the AAHA (https://www.aaha.org/resources/life-stage-canine-2019/spay-and-neuter-timing/)
/// - meeting the world, the AVSAB: mostly in the first three months.
/// - teeth: the MSD Veterinary Manual.
const firstYearSources = "WSAVA, ESCCAP, ministère de l'Agriculture, Manuel vétérinaire MSD";
const firstYearCheckedOn = 'décembre 2026';

/// In days: they are counted in weeks, for something this young.
const _firstShot = 6 * 7;
const _endOfFirstShot = 9 * 7;
const _lastShot = 16 * 7;
const _sixMonthShot = 26 * 7;
const _shotGap = (min: 14, max: 28);

/// A visit a little before its birthday is the one of its first year.
const _yearVisit = 335;

/// From there on, a dose is the one of its first year rather than of its six months.
const _yearShot = 300;

enum MilestoneKind {
  firstShot('Première dose de ses vaccins', short: 'Vaccins'),
  nextShots('La suite de ses vaccins', short: 'Vaccins'),
  dewormer('Vermifuge'),
  identity('Identification'),
  socialising('La découverte du monde'),
  teeth("Ses dents d'adulte"),
  neutering('Stérilisation'),
  sixMonthShot('Vaccins de ses 6 mois', short: 'Vaccins'),
  yearVisit("Sa visite d'un an");

  const MilestoneKind(this.title, {String? short}) : short = short ?? title;

  final String title;

  /// For a text that says the rest.
  final String short;

  /// The others are only good to know.
  bool get isNoted => this != socialising && this != teeth;
}

enum MilestoneStatus {
  /// Its record says so.
  done,
  now,

  /// Its time has passed, and nothing says that it was done. It may well have been, before the
  /// pet came home: never shown as late.
  toCheck,
  later,
}

class Milestone {
  const Milestone(this.kind, this.status, {required this.when, this.details});

  final MilestoneKind kind;
  final MilestoneStatus status;

  /// "Avant le 14 mars, ses 4 mois", or when it was done.
  final String when;

  /// Null once it is done.
  final String? details;

  bool get isPressing => status == MilestoneStatus.now || status == MilestoneStatus.toCheck;

  /// "Vaccins : la suivante vers le 31 déc.", in one line.
  String get summary =>
      '${kind.short} : '
      '${status == MilestoneStatus.toCheck ? 'à vérifier' : uncapitalized(when)}';
}

DateTime _plus(DateTime date, int days) => DateTime(date.year, date.month, date.day + days);

DateTime _latest(DateTime a, DateTime b) => a.isAfter(b) ? a : b;

bool _isDogOrCat(Pet pet) => const {'dog', 'cat'}.contains(pet.species);

/// Whether [pet] is in its first year, and a month more for the visit that ends it.
bool isInFirstYear(Pet pet, {DateTime? now}) =>
    !pet.isInMemory &&
    _isDogOrCat(pet) &&
    pet.birthDate != null &&
    ageInMonths(pet.birthDate!, now: now) <= 12;

/// "11 semaines", then "5 mois": weeks say more, as long as it grows that fast.
String youngAgeLabel(Pet pet, {DateTime? now}) {
  final weeks = daysUntil(now ?? DateTime.now(), now: pet.birthDate) ~/ 7;
  if (weeks < 1) return 'quelques jours';
  if (weeks * 7 >= _lastShot) {
    return ageLabel(pet.birthDate!, now: now, approximate: pet.birthDateApproximate);
  }
  final age = weeks == 1 ? '1\u00a0semaine' : '$weeks\u00a0semaines';
  return pet.birthDateApproximate ? 'environ $age' : age;
}

final _coreNames = {
  'dog': RegExp(r'chl?p|dhl?p|da2?p|carre|parvo|hepatite'),
  'cat': RegExp(r'typhus|coryza|panleuco|\brcp|\bcrp|\btcl?\b'),
};
final _otherNames = RegExp(
  r'\brage|rabi|lepto|\bl[24]\b|toux|chenil|\bkc\b|bordetella|leish|piro|babesi|lyme|'
  r'leucose|felv|chlam',
);

/// Whether a vaccine called [name] is one of those that every puppy or kitten needs, alone or
/// with others: "CHPPiL". They have many names, and "Nobivac" or "1er vaccin" is most likely
/// one too.
bool isCoreShot(String name, String species) {
  final plain = plainText(name).trim();
  final core = _coreNames[species];
  if (core == null || plain.isEmpty) return false;
  return core.hasMatch(plain) || !_otherNames.hasMatch(plain);
}

/// When the dose after the one [given] that day is due, and why, for a puppy or a kitten. Null
/// for any other pet or vaccine, and once the doses of its first months are over.
({DateTime date, String why})? nextShotAdvice(Pet pet, String name, DateTime given) {
  final birthDate = pet.birthDate;
  if (birthDate == null || !_isDogOrCat(pet) || !isCoreShot(name, pet.species)) return null;
  final age = daysUntil(given, now: birthDate);
  if (age < 0 || age >= _sixMonthShot) return null;
  if (age >= _lastShot) {
    return (
      date: _latest(_plus(birthDate, _sixMonthShot), _plus(given, _shotGap.max)),
      why:
          "Une dose à 6 mois protège ceux pour qui les premières n'ont pas suffi. Des vétos "
          'la font plutôt à un an : demande au tien.',
    );
  }
  final usual = _plus(given, _shotGap.max);
  final last = _plus(birthDate, _lastShot);
  return (
    // Rather one at 16 weeks than one just before, and another one after.
    date: usual.isAfter(last) ? _latest(last, _plus(given, _shotGap.min)) : usual,
    why:
        "À son âge, la dose suivante se fait 2 à 4 semaines après, jusqu'à ses 16 semaines. "
        'Confirme la date avec ton véto.',
  );
}

/// When a dose given on [doneOn] after [last] is due again, if [last] was one of its first
/// months: they don't follow each other at the same interval. Null for any other.
DateTime? dueAfterFirstShots(Pet pet, Vaccination last, {required DateTime doneOn}) {
  if (nextShotAdvice(pet, last.name, last.dateAdministered) == null) return null;
  return nextShotAdvice(pet, last.name, doneOn)?.date ?? addMonths(doneOn, 12);
}

/// The core vaccines among [vaccinations], the oldest first.
List<Vaccination> coreShots(Pet pet, List<Vaccination> vaccinations) => [
  for (final shot in vaccinations)
    if (isCoreShot(shot.name, pet.species)) shot,
]..sort((a, b) => a.dateAdministered.compareTo(b.dateAdministered));

/// The dewormers among [treatments], the oldest first.
List<Treatment> dewormers(List<Treatment> treatments) => [
  for (final treatment in treatments)
    if (treatment.type == 'dewormer') treatment,
]..sort((a, b) => a.dateGiven.compareTo(b.dateGiven));

/// What there is to do in the first year of [pet], in the order it comes. What nothing can be
/// done about any more is left out.
List<Milestone> firstYearOf(
  Pet pet, {
  required List<Vaccination> vaccinations,
  required List<Treatment> treatments,
  required List<VetVisit> vetVisits,
  required DateTime now,
}) {
  final steps = _FirstYear(pet, now);
  final shots = coreShots(pet, vaccinations);
  return [
    ?steps.firstShot(shots),
    ?steps.nextShots(shots),
    ?steps.dewormer(dewormers(treatments).lastOrNull),
    steps.identity(),
    ?steps.socialising(),
    ?steps.teeth(),
    steps.neutering(),
    ?steps.sixMonthShot(shots),
    steps.yearVisit(vetVisits),
  ];
}

/// The one to name first: something to do, or else what comes next.
Milestone? nextMilestone(List<Milestone> steps) =>
    steps.where((step) => step.isPressing && step.kind.isNoted).firstOrNull ??
    steps.where((step) => step.status == MilestoneStatus.later).firstOrNull;

class _FirstYear {
  _FirstYear(this.pet, this.now);

  final Pet pet;
  final DateTime now;

  late final _birth = pet.birthDate!;
  late final _age = _ageOn(now);
  late final _isCat = pet.species == 'cat';

  int _ageOn(DateTime day) => daysUntil(day, now: _birth);

  bool _hasCome(DateTime day) => daysUntil(day, now: now) <= 0;

  /// The day is only worth giving when the birthday is known.
  String _before(DateTime day, String age) => pet.birthDateApproximate
      ? 'Avant ses $age'
      : 'Avant le ${dayMonth(day)}, ses $age';

  String _from(DateTime day, String age) =>
      pet.birthDateApproximate ? 'Vers $age' : 'À partir du ${dayMonth(day)}, ses $age';

  Milestone? firstShot(List<Vaccination> shots) {
    const kind = MilestoneKind.firstShot;
    if (shots.firstOrNull case final first?) {
      return Milestone(
        kind,
        MilestoneStatus.done,
        when: 'Le ${shortDate(first.dateAdministered)}',
      );
    }
    if (_age < _firstShot) {
      return Milestone(
        kind,
        MilestoneStatus.later,
        when: _from(_plus(_birth, _firstShot), '6 semaines'),
        details: 'Elle se fait entre 6 et 8 semaines.',
      );
    }
    return Milestone(
      kind,
      _age < _endOfFirstShot ? MilestoneStatus.now : MilestoneStatus.toCheck,
      when: 'Entre 6 et 8 semaines',
      details:
          'Souvent faite avant son arrivée chez toi : regarde son carnet de santé, et note ici '
          'chaque dose déjà reçue.',
    );
  }

  Milestone? nextShots(List<Vaccination> shots) {
    const kind = MilestoneKind.nextShots;
    final others = _isCat
        ? 'Des sorties prévues ? Demande aussi le vaccin contre la leucose.'
        : 'Contre la leptospirose, deux doses, puis une chaque année.';
    final details =
        'Une dose toutes les 2 à 4 semaines, la dernière à 16 semaines ou après : plus tôt, les '
        'défenses venues de sa mère gênent le vaccin. $others';
    final complete = shots.where((shot) => _ageOn(shot.dateAdministered) >= _lastShot);
    if (complete.firstOrNull case final last?) {
      return Milestone(
        kind,
        MilestoneStatus.done,
        when: 'La dernière le ${shortDate(last.dateAdministered)}',
      );
    }
    final last = shots.lastOrNull;
    if (last == null) {
      // The first one says it all.
      return _age >= _lastShot
          ? null
          : Milestone(
              kind,
              MilestoneStatus.later,
              when: "Jusqu'à ses 16 semaines",
              details: details,
            );
    }
    final noted = last.nextDueDate;
    // Null for a dose from before its birth: one of the two dates is wrong.
    final advised =
        nextShotAdvice(pet, last.name, last.dateAdministered)?.date ??
        _plus(last.dateAdministered, _shotGap.max);
    if (noted != null && daysUntil(noted, now: advised) > _shotGap.min) {
      // Its vet stopped there, as many do: not up to this app to call it a mistake.
      return _age >= _sixMonthShot
          ? null
          : Milestone(
              kind,
              MilestoneStatus.now,
              when: 'La suivante le ${shortDate(noted)}',
              details:
                  'Une dose à 16 semaines ou après est souvent conseillée : demande à ton véto si '
                  "c'est utile.",
            );
    }
    final due = noted ?? advised;
    final day = '${noted == null ? 'vers ' : ''}le ${dayMonth(due)}';
    if (daysUntil(due, now: now) < 0) {
      return Milestone(
        kind,
        MilestoneStatus.toCheck,
        when: 'La suivante était prévue $day',
        details:
            'Déjà faite ? Note-la ici. Sinon, appelle ton véto : après une trop longue pause, il '
            'faut parfois reprendre.',
      );
    }
    return Milestone(
      kind,
      _hasCome(_plus(last.dateAdministered, _shotGap.min))
          ? MilestoneStatus.now
          : MilestoneStatus.later,
      when: 'La suivante $day',
      details: details,
    );
  }

  Milestone? sixMonthShot(List<Vaccination> shots) {
    const kind = MilestoneKind.sixMonthShot;
    final given = shots.where((shot) => _ageOn(shot.dateAdministered) >= _sixMonthShot);
    if (given.firstOrNull case final shot?) {
      return _ageOn(shot.dateAdministered) >= _yearShot
          ? null
          : Milestone(
              kind,
              MilestoneStatus.done,
              when: 'Le ${shortDate(shot.dateAdministered)}',
            );
    }
    const details =
        "Une dose de plus, au cas où les premières n'auraient pas suffi. Des vétos la font plutôt "
        'à un an : demande au tien.';
    final last = shots.lastOrNull;
    if (_age >= _sixMonthShot && (last == null || _ageOn(last.dateAdministered) < _lastShot)) {
      // The first ones come first.
      return null;
    }
    if (last?.nextDueDate case final noted? when _ageOn(noted) >= _sixMonthShot) {
      // Its vet prefers to wait for its first year.
      if (_ageOn(noted) >= _yearShot) return null;
      return Milestone(
        kind,
        _hasCome(noted) ? MilestoneStatus.now : MilestoneStatus.later,
        when: _hasCome(noted) ? 'Prévus le ${dayMonth(noted)}' : 'Le ${dayMonth(noted)}',
        details: details,
      );
    }
    return Milestone(
      kind,
      _age < _sixMonthShot ? MilestoneStatus.later : MilestoneStatus.now,
      when: _from(_plus(_birth, _sixMonthShot), '6 mois'),
      details: details,
    );
  }

  Milestone? dewormer(Treatment? last) {
    const kind = MilestoneKind.dewormer;
    const details =
        "Souvent chaque mois jusqu'à ses 6 mois, surtout en cas de sorties : ses vers passent aussi "
        "à l'homme. Ton véto te dira quel produit, et à quel rythme.";
    final end = addMonths(_birth, 6);
    if (_hasCome(end)) {
      return last == null
          ? const Milestone(
              kind,
              MilestoneStatus.toCheck,
              when: 'Rien de noté',
              details: 'Après 6 mois, tout dépend de sa vie : demande à ton véto combien de fois '
                  'par an.',
            )
          : Milestone(
              kind,
              MilestoneStatus.done,
              when: 'Le dernier le ${shortDate(last.dateGiven)}',
            );
    }
    if (last == null) {
      return Milestone(
        kind,
        MilestoneStatus.now,
        when: 'Rien de noté',
        details: details,
      );
    }
    final noted = last.nextDueDate;
    final due = noted ?? addMonths(last.dateGiven, 1);
    final day = '${noted == null ? 'vers ' : ''}le ${dayMonth(due)}';
    return Milestone(
      kind,
      _hasCome(_plus(due, -7)) ? MilestoneStatus.now : MilestoneStatus.later,
      when: _hasCome(_plus(due, 1)) ? 'Prévu $day' : 'Le prochain $day',
      details: details,
    );
  }

  Milestone identity() {
    const kind = MilestoneKind.identity;
    if (identificationLabel(pet) case final number?) {
      return Milestone(kind, MilestoneStatus.done, when: number);
    }
    final months = _isCat ? 7 : 4;
    final end = addMonths(_birth, months);
    return Milestone(
      kind,
      _hasCome(end) ? MilestoneStatus.toCheck : MilestoneStatus.now,
      when: _hasCome(end)
          ? 'Obligatoire depuis ses $months mois'
          : _before(end, '$months mois'),
      details:
          "Obligatoire, même avant une vente ou un don : c'est sans doute déjà fait. Note son numéro "
          'ici, et vérifie tes coordonnées sur i-cad.fr.',
    );
  }

  /// Not for a kitten, whose first weeks matter more: they are over when it comes home.
  Milestone? socialising() {
    final end = addMonths(_birth, 3);
    if (_isCat || _hasCome(end)) return null;
    return Milestone(
      MilestoneKind.socialising,
      MilestoneStatus.now,
      when: 'Surtout avant ${pet.birthDateApproximate ? '' : 'le ${dayMonth(end)}, '}ses 3 mois',
      details:
          'Des gens, des bruits, des chiens bien vaccinés, sans jamais forcer. Ton véto te dira où '
          'aller avant la fin de ses vaccins.',
    );
  }

  Milestone? teeth() {
    final (start, end) = (addMonths(_birth, 4), addMonths(_birth, 7));
    if (_hasCome(end)) return null;
    return Milestone(
      MilestoneKind.teeth,
      _hasCome(start) ? MilestoneStatus.now : MilestoneStatus.later,
      when: 'Entre 4 et 7 mois environ',
      details:
          "Ses dents de lait tombent. À 7 mois, s'il en reste une à côté d'une dent d'adulte, "
          'montre-la à ton véto.',
    );
  }

  Milestone neutering() {
    const kind = MilestoneKind.neutering;
    if (pet.neutered == true) {
      return Milestone(kind, MilestoneStatus.done, when: capitalized(neuteredLabel(pet)!));
    }
    final months = _isCat ? 4 : 5;
    final start = addMonths(_birth, months);
    return Milestone(
      kind,
      _hasCome(start) ? MilestoneStatus.now : MilestoneStatus.later,
      when: _hasCome(start) ? 'À voir avec ton véto' : 'À voir avec ton véto vers $months mois',
      details: switch (pet.sex) {
        _ when !_isCat =>
          'Le bon moment dépend de sa taille : vers 6 mois pour un petit chien, souvent une fois sa '
              'croissance finie pour un grand.',
        'male' => 'Un chat castré fugue, se bat et marque moins. Ton véto te dira quand.',
        _ => 'Ses premières chaleurs peuvent venir dès 4 mois. Parles-en à ton véto avant.',
      },
    );
  }

  Milestone yearVisit(List<VetVisit> visits) {
    const kind = MilestoneKind.yearVisit;
    final ofTheYear = [
      for (final visit in visits)
        if (_ageOn(visit.visitDate) >= _yearVisit) visit.visitDate,
    ]..sort();
    if (ofTheYear.firstOrNull case final day? when _hasCome(day)) {
      return Milestone(kind, MilestoneStatus.done, when: 'Le ${shortDate(day)}');
    }
    final birthday = addMonths(_birth, 12);
    return Milestone(
      kind,
      ofTheYear.isEmpty && _hasCome(birthday) ? MilestoneStatus.now : MilestoneStatus.later,
      when: switch (ofTheYear.firstOrNull) {
        final day? => 'Rendez-vous le ${dayMonth(day)}',
        null => pet.birthDateApproximate ? 'Vers 1 an' : 'Vers le ${dayMonth(birthday)}',
      },
      details:
          'Un examen complet, et les rappels à refaire chaque année. Demande aussi quand passer aux '
          'aliments pour adulte.',
    );
  }
}
