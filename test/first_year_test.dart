import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/first_year.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/models/treatment.dart';
import 'package:pawfolio/models/vaccination.dart';
import 'package:pawfolio/models/vet_visit.dart';

void main() {
  final born = DateTime(2026, 10, 8);

  Pet pet({
    String species = 'dog',
    DateTime? birthDate,
    bool approximate = false,
    String? microchip,
    bool? neutered,
    String? sex,
    DateTime? diedOn,
  }) => Pet(
    id: 'p1',
    ownerId: 'u1',
    name: 'Pixel',
    species: species,
    birthDate: birthDate ?? born,
    birthDateApproximate: approximate,
    microchip: microchip,
    neutered: neutered,
    sex: sex,
    diedOn: diedOn,
  );

  DateTime week(int count) => DateTime(born.year, born.month, born.day + 7 * count);

  Vaccination shot(DateTime date, {String name = 'CHPPiL', DateTime? next}) => Vaccination(
    id: '$name $date',
    petId: 'p1',
    name: name,
    dateAdministered: date,
    nextDueDate: next,
  );

  Treatment dewormer(DateTime date, {DateTime? next}) => Treatment(
    id: '$date',
    petId: 'p1',
    type: 'dewormer',
    name: 'Milbemax',
    dateGiven: date,
    nextDueDate: next,
  );

  List<Milestone> steps(
    DateTime now, {
    Pet? of,
    List<Vaccination> shots = const [],
    List<Treatment> treatments = const [],
    List<VetVisit> visits = const [],
  }) => firstYearOf(
    of ?? pet(),
    vaccinations: shots,
    treatments: treatments,
    vetVisits: visits,
    now: now,
  );

  Milestone? step(MilestoneKind kind, List<Milestone> steps) =>
      steps.where((step) => step.kind == kind).firstOrNull;

  group('who it is for', () {
    test('a dog or a cat, until a month after its first birthday', () {
      final now = DateTime(2026, 12, 24);
      expect(isInFirstYear(pet(), now: now), isTrue);
      expect(isInFirstYear(pet(species: 'cat'), now: now), isTrue);
      expect(isInFirstYear(pet(species: 'rabbit'), now: now), isFalse);
      expect(isInFirstYear(pet(diedOn: now), now: now), isFalse);

      expect(isInFirstYear(pet(), now: DateTime(2027, 11, 7)), isTrue);
      expect(isInFirstYear(pet(), now: DateTime(2027, 11, 8)), isFalse);
    });

    test('not without an age', () {
      const noAge = Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: 'dog');
      expect(isInFirstYear(noAge, now: DateTime(2026, 12, 24)), isFalse);
    });

    test('its age is in weeks as long as they count', () {
      expect(youngAgeLabel(pet(), now: DateTime(2026, 10, 10)), 'quelques jours');
      expect(youngAgeLabel(pet(), now: week(1)), '1\u00a0semaine');
      expect(youngAgeLabel(pet(), now: DateTime(2026, 12, 24)), '11\u00a0semaines');
      expect(youngAgeLabel(pet(), now: week(16)), '3\u00a0mois');
      expect(
        youngAgeLabel(pet(approximate: true), now: week(9)),
        'environ 9\u00a0semaines',
      );
    });
  });

  group('which vaccines every puppy or kitten needs', () {
    test('by their many names', () {
      for (final name in ['CHPPiL', 'CHP', 'DHPPi + L4', 'Maladie de Carré', 'Parvovirose', 'chppil']) {
        expect(isCoreShot(name, 'dog'), isTrue, reason: name);
      }
      for (final name in ['Typhus-coryza', 'RCP', 'TCL', 'Typhus', 'RCP + leucose']) {
        expect(isCoreShot(name, 'cat'), isTrue, reason: name);
      }
    });

    test('a name that says nothing is most likely one too', () {
      expect(isCoreShot('1er vaccin', 'dog'), isTrue);
      expect(isCoreShot('Nobivac', 'cat'), isTrue);
    });

    test('not the others', () {
      for (final name in ['Rage', 'Leptospirose', 'L4', 'Toux du chenil', 'Leishmaniose', 'Piroplasmose']) {
        expect(isCoreShot(name, 'dog'), isFalse, reason: name);
      }
      for (final name in ['Leucose', 'FeLV', 'Rage', 'Chlamydiose']) {
        expect(isCoreShot(name, 'cat'), isFalse, reason: name);
      }
      expect(isCoreShot('', 'dog'), isFalse);
      expect(isCoreShot('Myxomatose', 'rabbit'), isFalse);
    });
  });

  group('the next dose', () {
    DateTime? next(DateTime given, {String name = 'CHPPiL', Pet? of}) =>
        nextShotAdvice(of ?? pet(), name, given)?.date;

    test('comes four weeks later', () {
      expect(next(week(8)), week(12));
      expect(next(week(12)), week(16));
    });

    test('rather at sixteen weeks than right before', () {
      expect(next(week(13)), week(16));
      // Not sooner than two weeks after the last one.
      expect(next(week(15)), week(17));
    });

    test('then at six months', () {
      expect(next(week(16)), week(26));
      expect(next(week(24)), week(28));
      expect(next(week(26)), isNull);
    });

    test('is only known for these vaccines, and this young', () {
      expect(next(week(12), name: 'Rage'), isNull);
      expect(next(week(12), of: pet(species: 'rabbit')), isNull);
      expect(next(DateTime(2026, 10, 1)), isNull, reason: 'before its birth');
      expect(next(week(100)), isNull);
    });

    test('does not follow the interval of the first ones', () {
      expect(dueAfterFirstShots(pet(), shot(week(8)), doneOn: week(12)), week(16));
      expect(dueAfterFirstShots(pet(), shot(week(16)), doneOn: week(26)), DateTime(2028, 4, 8));
      // From there on, the usual one does.
      expect(dueAfterFirstShots(pet(), shot(week(26)), doneOn: week(78)), isNull);
    });
  });

  group('its vaccines', () {
    test('the first dose is in its health book', () {
      final before = step(MilestoneKind.firstShot, steps(week(5)))!;
      expect(before.status, MilestoneStatus.later);
      expect(before.when, 'À partir du 19 nov., ses 6 semaines');

      expect(step(MilestoneKind.firstShot, steps(week(7)))!.status, MilestoneStatus.now);

      final after = steps(week(11));
      expect(step(MilestoneKind.firstShot, after)!.status, MilestoneStatus.toCheck);
      expect(step(MilestoneKind.nextShots, after)!.status, MilestoneStatus.later);
      // Once it is too old for them, one line is enough.
      expect(step(MilestoneKind.nextShots, steps(week(20))), isNull);
    });

    test('the next one follows the last one', () {
      final all = steps(DateTime(2026, 12, 24), shots: [shot(week(8))]);
      final first = step(MilestoneKind.firstShot, all)!;
      expect(first.status, MilestoneStatus.done);
      expect(first.when, 'Le 3 déc. 2026');
      expect(first.details, isNull);

      final next = step(MilestoneKind.nextShots, all)!;
      expect(next.status, MilestoneStatus.now);
      expect(next.when, 'La suivante vers le 31 déc.');
      // Too soon.
      expect(
        step(MilestoneKind.nextShots, steps(week(9), shots: [shot(week(8))]))!.status,
        MilestoneStatus.later,
      );
    });

    test("the vet's date comes before the advice", () {
      final next = step(
        MilestoneKind.nextShots,
        steps(DateTime(2026, 12, 24), shots: [shot(week(8), next: DateTime(2026, 12, 29))]),
      )!;
      expect(next.when, 'La suivante le 29 déc.');
    });

    test('a dose that was not noted is to be checked, not late', () {
      final next = step(MilestoneKind.nextShots, steps(week(14), shots: [shot(week(8))]))!;
      expect(next.status, MilestoneStatus.toCheck);
      expect(next.when, 'La suivante était prévue vers le 31 déc.');
    });

    test('a vet who stops before sixteen weeks is not contradicted', () {
      final shots = [shot(week(8)), shot(week(12), next: DateTime(2027, 12, 31))];
      final next = step(MilestoneKind.nextShots, steps(week(20), shots: shots))!;
      expect(next.status, MilestoneStatus.now);
      expect(next.when, 'La suivante le 31 déc. 2027');
      expect(next.details, contains('demande à ton véto'));
      final later = steps(week(30), shots: shots);
      expect(step(MilestoneKind.nextShots, later), isNull);
      expect(step(MilestoneKind.sixMonthShot, later), isNull);
    });

    test('a date from before its birth does no harm', () {
      final all = steps(week(8), shots: [shot(DateTime(2026, 9, 20))]);
      expect(step(MilestoneKind.nextShots, all)!.status, MilestoneStatus.toCheck);
    });

    test('they are over at sixteen weeks, but for the one of its six months', () {
      final shots = [shot(week(8)), shot(week(12)), shot(week(16))];
      final all = steps(week(17), shots: shots);
      expect(step(MilestoneKind.nextShots, all)!.status, MilestoneStatus.done);
      expect(step(MilestoneKind.nextShots, all)!.when, 'La dernière le 28 janv. 2027');
      expect(step(MilestoneKind.sixMonthShot, all)!.status, MilestoneStatus.later);
      expect(step(MilestoneKind.sixMonthShot, all)!.when, 'À partir du 8 avr., ses 6 mois');

      expect(
        step(MilestoneKind.sixMonthShot, steps(week(27), shots: shots))!.status,
        MilestoneStatus.now,
      );
      final given = steps(week(28), shots: [...shots, shot(week(27))]);
      expect(step(MilestoneKind.sixMonthShot, given)!.status, MilestoneStatus.done);
    });

    test('nor is a vet who waits for its first year', () {
      final shots = [shot(week(16), next: DateTime(2028, 1, 28))];
      expect(step(MilestoneKind.sixMonthShot, steps(week(27), shots: shots)), isNull);
      // Given at a year, it isn't the one of its six months.
      final given = steps(week(53), shots: [...shots, shot(week(52))]);
      expect(step(MilestoneKind.sixMonthShot, given), isNull);
    });

    test('the vaccine against rabies is not one of them', () {
      final all = steps(week(13), shots: [shot(week(12), name: 'Rage')]);
      expect(step(MilestoneKind.firstShot, all)!.status, MilestoneStatus.toCheck);
    });
  });

  group('worms', () {
    Milestone? worms(DateTime now, [List<Treatment> given = const []]) =>
        step(MilestoneKind.dewormer, steps(now, treatments: given));

    test('are for now, until a dewormer is noted', () {
      expect(worms(week(10))!.status, MilestoneStatus.now);
      expect(worms(week(10))!.when, 'Rien de noté');
    });

    test('the next one is about a month later', () {
      final given = [dewormer(DateTime(2026, 12, 3))];
      expect(worms(DateTime(2026, 12, 24), given)!.status, MilestoneStatus.later);
      expect(worms(DateTime(2026, 12, 24), given)!.when, 'Le prochain vers le 3 janv.');
      expect(worms(DateTime(2026, 12, 28), given)!.status, MilestoneStatus.now);
      expect(worms(DateTime(2027, 1, 4), given)!.when, 'Prévu vers le 3 janv.');
    });

    test('or on the day that was chosen', () {
      final given = [dewormer(DateTime(2026, 12, 3), next: DateTime(2026, 12, 17))];
      expect(worms(DateTime(2026, 12, 12), given)!.when, 'Le prochain le 17 déc.');
    });

    test('no longer follow its age after six months', () {
      expect(worms(DateTime(2027, 4, 8))!.status, MilestoneStatus.toCheck);
      final given = [dewormer(DateTime(2027, 3, 20))];
      expect(worms(DateTime(2027, 4, 8), given)!.status, MilestoneStatus.done);
      expect(worms(DateTime(2027, 4, 8), given)!.when, 'Le dernier le 20 mars 2027');
    });
  });

  group('the rest', () {
    test('identification is compulsory, sooner for a dog', () {
      final dog = step(MilestoneKind.identity, steps(week(11)))!;
      expect(dog.status, MilestoneStatus.now);
      expect(dog.when, 'Avant le 8 févr., ses 4 mois');
      final cat = step(MilestoneKind.identity, steps(week(11), of: pet(species: 'cat')))!;
      expect(cat.when, 'Avant le 8 mai, ses 7 mois');

      final late = step(MilestoneKind.identity, steps(DateTime(2027, 2, 8)))!;
      expect(late.status, MilestoneStatus.toCheck);
      expect(late.when, 'Obligatoire depuis ses 4 mois');

      final done = steps(week(11), of: pet(microchip: '250269812345678'));
      expect(step(MilestoneKind.identity, done)!.status, MilestoneStatus.done);
      expect(step(MilestoneKind.identity, done)!.when, contains('250'));
    });

    test('meeting the world is for puppies, until three months', () {
      expect(step(MilestoneKind.socialising, steps(week(11))), isNotNull);
      expect(step(MilestoneKind.socialising, steps(DateTime(2027, 1, 8))), isNull);
      expect(step(MilestoneKind.socialising, steps(week(11), of: pet(species: 'cat'))), isNull);
    });

    test('adult teeth come from four to seven months', () {
      MilestoneStatus? teeth(DateTime now) => step(MilestoneKind.teeth, steps(now))?.status;
      expect(teeth(week(11)), MilestoneStatus.later);
      expect(teeth(DateTime(2027, 2, 8)), MilestoneStatus.now);
      expect(teeth(DateTime(2027, 5, 8)), isNull);
    });

    test('neutering is a talk with the vet, sooner for a cat', () {
      final soon = DateTime(2027, 2, 10);
      expect(step(MilestoneKind.neutering, steps(soon))!.status, MilestoneStatus.later);
      final female = steps(soon, of: pet(species: 'cat', sex: 'female'));
      expect(step(MilestoneKind.neutering, female)!.status, MilestoneStatus.now);
      expect(step(MilestoneKind.neutering, female)!.details, contains('chaleurs'));
      final male = steps(soon, of: pet(species: 'cat', sex: 'male'));
      expect(step(MilestoneKind.neutering, male)!.details, isNot(contains('chaleurs')));

      final done = steps(soon, of: pet(neutered: true, sex: 'female'));
      expect(step(MilestoneKind.neutering, done)!.status, MilestoneStatus.done);
      expect(step(MilestoneKind.neutering, done)!.when, 'Stérilisée');
    });

    test('its first year ends with a visit', () {
      VetVisit visit(DateTime day) =>
          VetVisit(id: '$day', petId: 'p1', visitDate: day, reason: 'Vaccins');
      final birthday = DateTime(2027, 10, 8);
      Milestone last(DateTime now, [List<VetVisit> visits = const []]) =>
          step(MilestoneKind.yearVisit, steps(now, visits: visits))!;

      expect(last(week(11)).status, MilestoneStatus.later);
      expect(last(week(11)).when, 'Vers le 8 oct.');
      expect(last(birthday, [visit(week(9))]).status, MilestoneStatus.now);

      final planned = last(birthday, [visit(DateTime(2027, 10, 15))]);
      expect(planned.status, MilestoneStatus.later);
      expect(planned.when, 'Rendez-vous le 15 oct.');
      expect(last(birthday, [visit(DateTime(2027, 9, 28))]).status, MilestoneStatus.done);
    });

    test('an age that is only known roughly gives no exact day', () {
      final all = steps(week(11), of: pet(approximate: true));
      expect(step(MilestoneKind.identity, all)!.when, 'Avant ses 4 mois');
      expect(step(MilestoneKind.socialising, all)!.when, 'Surtout avant ses 3 mois');
      expect(step(MilestoneKind.sixMonthShot, all)!.when, 'Vers 6 mois');
      expect(step(MilestoneKind.yearVisit, all)!.when, 'Vers 1 an');
    });
  });

  group('in one line', () {
    test('what there is to do, before what is only good to know', () {
      final all = steps(
        DateTime(2026, 12, 24),
        of: pet(microchip: '250269812345678'),
        shots: [shot(week(8))],
        treatments: [dewormer(week(8))],
      );
      expect(nextMilestone(all)!.summary, 'Vaccins : la suivante vers le 31 déc.');
      expect(nextMilestone(steps(week(11)))!.summary, 'Vaccins : à vérifier');
    });

    test('or what comes next', () {
      final all = steps(
        week(9),
        of: pet(microchip: '250269812345678'),
        shots: [shot(week(8))],
        treatments: [dewormer(week(8))],
      );
      expect(nextMilestone(all)!.kind, MilestoneKind.nextShots);
      expect(nextMilestone(const []), isNull);
    });
  });
}
