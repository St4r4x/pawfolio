import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/models/moment.dart';
import 'package:pawfolio/models/sitter_sheet.dart';

void main() {
  /// As sitter_sheet() answers.
  Map<String, dynamic> answer() => {
    'sitter': 'Léa',
    'from_day': '2026-12-24',
    'until_day': '2027-01-02',
    'host': 'Camille',
    'vet': {
      'id': 'v1',
      'place_id': 'node/1',
      'name': 'Clinique des Lilas',
      'address': null,
      'latitude': 45.75,
      'longitude': 4.85,
      'phone': '04 72 00 00 00',
      'on_call_phone': null,
      'website': null,
      'opening_hours': null,
      'hours_seen_on': null,
      'takes_emergencies': true,
    },
    'pets': [
      {
        'id': 'rex',
        'name': 'Rex',
        'species': 'dog',
        'breed': null,
        'birth_date': '2021-09-20',
        'birth_date_approximate': false,
        'photo_url': null,
        'sex': 'male',
        'neutered': true,
        'microchip': '250269812345678',
        'tattoo': null,
        'allergies': 'Poulet',
        'conditions': null,
        'meals': 'Matin et soir',
        'habits': null,
        'care_contact': '06 00 00 00 00',
        'meals_per_day': 2,
        'moments': [
          {
            'id': 'm2',
            'pet_id': 'rex',
            'kind': 'meal',
            'happened_at': '2026-12-26T07:05:00Z',
            'noted_by': 'me',
            'sitter': 'Léa',
          },
          {
            'id': 'm1',
            'pet_id': 'rex',
            'kind': 'swim',
            'happened_at': '2026-12-25T07:05:00Z',
            'noted_by': null,
            'sitter': 'Camille',
          },
        ],
        'treatments': [
          {
            'id': 't1',
            'pet_id': 'rex',
            'type': 'other',
            'name': 'Cardalis',
            'amount': '½ comprimé',
            'notes': null,
            'date_given': '2026-03-02',
            'dose_times': ['08:00:00', '20:00:00'],
            'spaced_times': null,
            'every_days': null,
            'weekdays': null,
            'last_day': null,
            'treatment_doses': [
              {
                'day': '2026-12-26',
                'number': 0,
                'given_at': '2026-12-26T07:12:00Z',
                'given_by': null,
                'sitter': 'Camille',
              },
            ],
          },
        ],
        'reminders': [
          {
            'pet_id': 'rex',
            'label': 'Milbemax',
            'due_date': '2026-12-28',
            'due_time': null,
            'source': 'treatment',
            'record_id': 't2',
            'amount': '1 comprimé',
          },
          {
            'pet_id': 'rex',
            'label': 'Inconnu',
            'due_date': '2026-12-28',
            'due_time': null,
            'source': 'something new',
            'record_id': 'x',
            'amount': null,
          },
        ],
        'routines': [
          {
            'id': 'c1',
            'pet_id': 'rex',
            'kind': 'brushing',
            'name': null,
            'every': 1,
            'unit': 'week',
            'due_from': '2026-12-20',
            'done_on': null,
          },
        ],
      },
    ],
  };

  test('is read from what the database answers', () {
    final sheet = SitterSheet.fromJson(answer());
    expect(sheet.vet?.clinic.name, 'Clinique des Lilas');
    expect(sheet.contacts, ['06 00 00 00 00']);
    final it = sheet.pets.single;
    expect(it.pet.name, 'Rex');
    expect(it.pet.allergies, 'Poulet');
    expect(it.pet.care.meals, 'Matin et soir');
    expect(it.mealsPerDay, 2);
    // Something that only a later version knows is left out.
    expect([for (final moment in it.moments) moment.kind], [MomentKind.meal]);
    expect([for (final due in it.reminders) due.label], ['Milbemax', 'Brossage']);
    expect(it.treatments.single.given.values.single.sitter, 'Camille');
  });

  test('has nothing left once its pets are gone', () {
    expect(SitterSheet.fromJson({...answer(), 'pets': null, 'vet': null}).pets, isEmpty);
  });

  test('tells what is planned until the end of the stay', () {
    final sheet = SitterSheet.fromJson(answer());
    final tasks = sheet.pets.single.tasksOf(sheet, now: DateTime(2026, 12, 26, 9));
    expect(
      [for (final task in tasks) (task.label, task.when)],
      [
        ('Cardalis, ½ comprimé', 'Chaque jour à 8 h et 20 h'),
        ('Brossage', 'Chaque semaine'),
        ('Milbemax, 1 comprimé', 'Lundi 28 décembre'),
      ],
    );
  });

  test('the doses of the day come in order, after the one of last night', () {
    final it = SitterSheet.fromJson(answer()).pets.single;
    String label(DateTime now) => [
      for (final (course, dose) in it.dosesOf(now)) '${course.name} ${dose.day.day}/${dose.number}',
    ].join(', ');
    expect(label(DateTime(2026, 12, 26, 12)), 'Cardalis 26/0, Cardalis 26/1');
    // Until the next one is due, and it was not given.
    expect(label(DateTime(2026, 12, 27, 1)), 'Cardalis 26/1, Cardalis 27/0, Cardalis 27/1');
    expect(label(DateTime(2026, 12, 27, 9)), 'Cardalis 27/0, Cardalis 27/1');
  });

  test('begins on its first day', () {
    final sheet = SitterSheet.fromJson(answer());
    expect(sheet.hasBegun(now: DateTime(2026, 12, 23, 23, 59)), isFalse);
    expect(sheet.hasBegun(now: DateTime(2026, 12, 24)), isTrue);
  });
}
