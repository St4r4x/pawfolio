import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/models/pet_document.dart';
import 'package:pawfolio/models/treatment.dart';
import 'package:pawfolio/models/vaccination.dart';
import 'package:pawfolio/travel.dart';

void main() {
  final now = DateTime(2026, 12, 26, 10);

  Pet pet({String species = 'dog', String? microchip = '250269812345678', DateTime? born}) => Pet(
    id: 'p1',
    ownerId: 'u1',
    name: 'Rex',
    species: species,
    microchip: microchip,
    birthDate: born,
  );

  Vaccination shot(DateTime date, {DateTime? until, String name = 'Rage'}) => Vaccination(
    id: '$date',
    petId: 'p1',
    name: name,
    dateAdministered: date,
    nextDueDate: until,
  );

  PetDocument document(String name) => PetDocument(
    id: name,
    petId: 'p1',
    name: name,
    path: 'u1/p1/a.jpg',
    mimeType: 'image/jpeg',
    createdAt: now,
  );

  Treatment dewormer(DateTime date) =>
      Treatment(id: 't', petId: 'p1', type: 'dewormer', name: 'Milbemax', dateGiven: date);

  final valid = [shot(DateTime(2026, 3, 2), until: DateTime(2027, 3, 2))];
  final passport = [document('Passeport')];

  List<TravelStep> steps({
    Pet? of,
    Destination to = Destination.europe,
    List<Vaccination>? vaccinations,
    List<Treatment> treatments = const [],
    List<PetDocument>? documents,
    DateTime? on,
  }) => travelSteps(
    of ?? pet(),
    destination: to,
    vaccinations: vaccinations ?? valid,
    treatments: treatments,
    documents: documents ?? passport,
    now: now,
    departure: on,
  );

  TravelStep rabies(List<Vaccination> vaccinations, {Pet? of, DateTime? on}) => steps(
    vaccinations: vaccinations,
    of: of,
    on: on,
  ).singleWhere((step) => step.need == TravelNeed.rabies);

  test('is about the dogs and cats that are still there', () {
    expect(canCheckTravel(pet()), isTrue);
    expect(canCheckTravel(pet(species: 'cat')), isTrue);
    expect(canCheckTravel(pet(species: 'rabbit')), isFalse);
    expect(
      canCheckTravel(
        Pet(id: 'p', ownerId: 'u', name: 'Rex', species: 'dog', diedOn: DateTime(2026)),
      ),
      isFalse,
    );
  });

  test('what each destination asks for', () {
    List<TravelNeed> needs(Destination to, {Pet? of}) =>
        [for (final step in steps(to: to, of: of)) step.need];

    const usual = [TravelNeed.microchip, TravelNeed.rabies, TravelNeed.passport];
    expect(needs(Destination.france), [TravelNeed.microchip, TravelNeed.rabies]);
    expect(needs(Destination.europe), usual);
    expect(needs(Destination.wormFree), [...usual, TravelNeed.dewormer]);
    expect(needs(Destination.unitedKingdom), [...usual, TravelNeed.dewormer]);
    // Dogs only.
    expect(needs(Destination.wormFree, of: pet(species: 'cat')), usual);
    expect(needs(Destination.elsewhere), [...usual, TravelNeed.bloodTest]);
  });

  test('says in a few words where the pet stands', () {
    (TravelStatus, String) verdict(List<TravelStep> steps) {
      final (:status, :title) = travelVerdict('Rex', steps);
      return (status, title);
    }

    expect(verdict(steps()), (TravelStatus.ready, 'Tout est prêt pour Rex'));
    expect(verdict(steps(to: Destination.france)), (TravelStatus.ready, 'Tout est prêt pour Rex'));
    expect(verdict(steps(documents: [document('Radio')])), (
      TravelStatus.missing,
      'Il manque une chose',
    ));
    expect(
      verdict(steps(of: pet(microchip: null), vaccinations: [], documents: [])),
      (TravelStatus.missing, 'Il manque 3 choses'),
    );
    expect(
      verdict(steps(vaccinations: [shot(DateTime(2026, 12, 20), until: DateTime(2027, 12, 20))])),
      (TravelStatus.waiting, 'Pas avant le 10 janv.'),
    );
    expect(verdict(steps(to: Destination.unitedKingdom)), (
      TravelStatus.toPlan,
      'Reste à prévoir : vermifuge chez le véto',
    ));
  });

  test('a tattoo is enough at home, not to cross a border', () {
    const tattooed = Pet(
      id: 'p1',
      ownerId: 'u1',
      name: 'Rex',
      species: 'dog',
      tattoo: '2ABC123',
    );
    final home = steps(to: Destination.france, of: tattooed).first;
    expect((home.need, home.status), (TravelNeed.microchip, TravelStatus.ready));
    expect(home.details, 'Son tatouage, 2ABC123, suffit en France.');
    for (final to in Destination.values.where((it) => it != Destination.france)) {
      final abroad = steps(to: to, of: tattooed).first;
      expect(abroad.status, TravelStatus.missing, reason: to.label);
      expect(abroad.details, contains('juillet 2011'));
    }
    // With both, the chip is what counts.
    const both = Pet(
      id: 'p1',
      ownerId: 'u1',
      name: 'Rex',
      species: 'dog',
      microchip: '250269812345678',
      tattoo: '2ABC123',
    );
    expect(steps(of: both).first.status, TravelStatus.ready);
  });

  test('a passport is found whatever it is called exactly', () {
    expect(
      passportsIn([document('PASSEPORT Rex.pdf'), document('Ordonnance')]).single.name,
      'PASSEPORT Rex.pdf',
    );
  });

  group('the rabies vaccine', () {
    test('is found under the names vets write', () {
      for (final (name, expected) in [
        ('Rage', true),
        ('CHPPiL + rage', true),
        ('Nobivac Rabies', true),
        ('Rabigen Mono', true),
        ('Antirabique', true),
        ('Leptospirose', false),
        ('Coragen', false),
      ]) {
        expect(isAgainstRabies(shot(now, name: name)), expected, reason: name);
      }
    });

    test('has to be there', () {
      expect(rabies([]).status, TravelStatus.missing);
      expect(rabies([shot(DateTime(2026), name: 'Leptospirose')]).status, TravelStatus.missing);
    });

    test('counts 21 days after the first one', () {
      final first = [shot(DateTime(2026, 12, 20), until: DateTime(2027, 12, 20))];

      final step = rabies(first);
      expect((step.status, step.from), (TravelStatus.waiting, DateTime(2027, 1, 10)));
      expect(step.details, 'Il compte à partir du 10 janv., 3 semaines après avoir été fait.');
      expect(rabies(first, on: DateTime(2027, 1, 9)).status, TravelStatus.waiting);
      expect(rabies(first, on: DateTime(2027, 1, 10)).status, TravelStatus.ready);
    });

    test('counts at once when it was renewed in time', () {
      final renewed = shot(DateTime(2026, 12, 20), until: DateTime(2027, 12, 20));

      // Its due date is forgotten once the next one is saved.
      expect(rabies([renewed, shot(DateTime(2026, 1, 5))]).status, TravelStatus.ready);
      expect(
        rabies([renewed, shot(DateTime(2024, 1, 5), until: DateTime(2027, 1, 5))]).status,
        TravelStatus.ready,
      );
      // Too late: it starts again from nothing.
      expect(rabies([renewed, shot(DateTime(2025, 12, 5))]).status, TravelStatus.waiting);
    });

    test('has to last until the departure', () {
      final last = [shot(DateTime(2026, 1, 15), until: DateTime(2027, 1, 15))];

      expect(rabies(last).details, "Valable jusqu'au 15 janv. 2027.");
      expect(rabies(last, on: DateTime(2027, 1, 15)).status, TravelStatus.ready);
      final tooLate = rabies(last, on: DateTime(2027, 1, 16));
      expect(tooLate.status, TravelStatus.missing);
      expect(tooLate.details, contains('fais le rappel avant cette date'));

      final over = rabies([shot(DateTime(2025, 11, 19), until: DateTime(2026, 11, 19))]);
      expect(over.status, TravelStatus.missing);
      expect(over.details, contains("n'est plus valable depuis le 19 nov. 2026"));
    });

    test('without a due date, is trusted for a year', () {
      expect(rabies([shot(DateTime(2026, 3, 2))]).details, 'Fait le 2 mars 2026.');
      final old = rabies([shot(DateTime(2025, 3, 2))]);
      expect(old.status, TravelStatus.missing);
      expect(old.details, contains('Regarde sur son passeport'));
    });

    test('is for pets of 12 weeks and more', () {
      final puppy = pet(born: DateTime(2026, 11, 1));
      expect(rabies([], of: puppy).details, contains('possible à partir du 24 janv.'));
      expect(
        rabies([shot(DateTime(2026, 12, 20))], of: puppy).status,
        TravelStatus.missing,
      );

      final older = pet(born: DateTime(2026, 8, 1));
      final tooEarly = shot(DateTime(2026, 9, 20), until: DateTime(2027, 9, 20));
      expect(rabies([tooEarly], of: older).details, contains('à refaire'));
      // The next one is then the first that counts.
      expect(
        rabies([tooEarly, shot(DateTime(2026, 12, 20))], of: older).status,
        TravelStatus.waiting,
      );
    });
  });

  group('the dewormer', () {
    TravelStep step({List<Treatment> treatments = const [], DateTime? on}) => steps(
      to: Destination.wormFree,
      treatments: treatments,
      on: on,
    ).last;

    test('is given from 5 days to one day before arriving', () {
      final arrival = DateTime(2027, 1, 12);
      expect(step().details, contains('Entre 1 et 5 jours'));
      expect(step(on: arrival).details, contains('Entre le 7 janv. et le 11 janv.'));

      for (final (day, expected) in [
        (6, TravelStatus.toPlan),
        (7, TravelStatus.ready),
        (11, TravelStatus.ready),
        (12, TravelStatus.toPlan),
      ]) {
        expect(
          step(on: arrival, treatments: [dewormer(DateTime(2027, 1, day))]).status,
          expected,
          reason: '$day',
        );
      }
    });
  });
}
