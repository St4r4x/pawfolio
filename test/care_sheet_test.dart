import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/care_sheet.dart';
import 'package:pawfolio/export/care_sheet_pdf.dart';
import 'package:pawfolio/export/share_file.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/models/treatment.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/vets/vet_clinic.dart';

import 'due_item.dart';

DueItem _due(String label, DateTime date, {ReminderSource source = ReminderSource.treatment}) =>
    DueItem(
      petId: 'p1',
      petName: 'Rex',
      label: label,
      dueDate: date,
      source: source,
      recordId: label,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final now = DateTime(2026, 12, 24, 15);
  final reminders = [
    _due('En retard', DateTime(2026, 12, 20)),
    _due('Aujourd\'hui', DateTime(2026, 12, 24)),
    _due('Rage', DateTime(2026, 12, 26), source: ReminderSource.vaccination),
    _due('Milbemax', DateTime(2026, 12, 28)),
    _due('Contrôle', DateTime(2027, 1, 2), source: ReminderSource.vetVisit),
    _due('Plus tard', DateTime(2027, 1, 23)),
    _due('Trop tard', DateTime(2027, 1, 24)),
  ];

  List<String> labels({DateTime? from, DateTime? until}) => [
    for (final task in careTasks(
      reminders: reminders,
      treatments: const [],
      now: now,
      from: from,
      until: until,
    ))
      task.label,
  ];

  test('lists what falls within the stay, both days included', () {
    expect(
      labels(from: DateTime(2026, 12, 28), until: DateTime(2027, 1, 2)),
      ['Milbemax', 'Rendez-vous véto : Contrôle'],
    );
    expect(labels(until: DateTime(2026, 12, 28)), ["Aujourd'hui", 'Milbemax']);
  });

  test('without dates, looks a month ahead', () {
    expect(labels(), ["Aujourd'hui", 'Milbemax', 'Rendez-vous véto : Contrôle', 'Plus tard']);
  });

  test('says how to give a treatment', () {
    final [task] = careTasks(
      reminders: [reminders[3]],
      treatments: [
        Treatment(
          id: 'Milbemax',
          petId: 'p1',
          type: 'dewormer',
          name: 'Milbemax',
          dateGiven: DateTime(2026, 9, 28),
          notes: 'Avec le repas',
        ),
      ],
      now: now,
    );
    expect(task.notes, 'Avec le repas');

    final [due] = careTasks(
      reminders: [dueItem('Milbemax', now, source: ReminderSource.treatment, amount: '2 comprimés')],
      treatments: const [],
      now: now,
    );
    expect(due.label, 'Milbemax, 2 comprimés');
  });

  test('says at what time to be at the vet\'s', () {
    final [task] = careTasks(
      reminders: [
        dueItem(
          'Contrôle',
          DateTime(2026, 12, 28),
          source: ReminderSource.vetVisit,
          time: const TimeOfDay(hour: 8, minute: 30),
        ),
      ],
      treatments: const [],
      now: now,
    );
    expect(task.when, 'Lundi 28 décembre à 8 h 30');
  });

  test('names the stay, whatever is known of it', () {
    final from = DateTime(2026, 12, 26);
    final until = DateTime(2027, 1, 1);
    expect(stayLabel(from, until), 'Du 26 décembre 2026 au 1er janvier 2027');
    expect(stayLabel(from, null), 'À partir du 26 décembre 2026');
    expect(stayLabel(null, until), "Jusqu'au 1er janvier 2027");
    expect(stayLabel(null, null), isNull);
  });

  test('draws a sheet, full or almost empty', () async {
    const pet = Pet(id: 'p1', ownerId: 'u1', name: 'Rex 🐶', species: 'dog');
    for (final sheet in [
      const CareSheet(pet: pet),
      CareSheet(
        pet: pet.withCare((
          meals: 'Des croquettes 🥣, ' * 200,
          habits: 'Une promenade.',
          contact: '06 00 00 00 00',
        )),
        from: now,
        until: DateTime(2027),
        tasks: [(label: 'Milbemax', when: 'Jeudi 24 décembre', notes: 'Avec le repas')],
        vet: const VetClinic(
          id: 'n/1',
          name: 'Clinique des Lilas',
          latitude: 0,
          longitude: 0,
          phone: '04 72 00 00 00',
          onCallPhone: '06 00 00 00 00',
        ),
      ),
    ]) {
      final bytes = await buildCareSheetPdf(sheet, now: now);
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    }
  });

  test('a file name leaves out what a phone refuses', () {
    expect(safeFileName('Rex / "Rexy".pdf'), 'Rex - -Rexy-.pdf');
  });

  group('a treatment over several days', () {
    List<(String, String)> tasks(Treatment course, {DateTime? from, DateTime? until}) => [
      for (final task in careTasks(
        reminders: [?DueItem.nextDose(course, petName: 'Rex', now: now)],
        treatments: [course],
        now: now,
        from: from,
        until: until,
      ))
        (task.label, task.when),
    ];
    Treatment course(
      DateTime from, [
      DateTime? lastDay,
      int? everyDays,
      List<int> weekdays = const [],
    ]) => Treatment(
      everyDays: everyDays,
      weekdays: weekdays,
      id: 't1',
      petId: 'p1',
      type: 'other',
      name: 'Amoxicilline',
      amount: '2 ml',
      dateGiven: from,
      doseTimes: const [TimeOfDay(hour: 8, minute: 0), TimeOfDay(hour: 20, minute: 0)],
      lastDay: lastDay,
    );

    test('is given every day of the stay, once on the sheet', () {
      expect(
        tasks(
          course(DateTime(2026, 12, 20)),
          from: DateTime(2026, 12, 26),
          until: DateTime(2027, 1, 2),
        ),
        [('Amoxicilline, 2 ml', 'Chaque jour à 8 h et 20 h')],
      );
    });

    test('says when it starts and stops, if that is during the stay', () {
      final from = DateTime(2026, 12, 26);
      final until = DateTime(2027, 1, 2);
      expect(
        tasks(course(DateTime(2026, 12, 28), DateTime(2027, 1, 1)), from: from, until: until),
        [
          (
            'Amoxicilline, 2 ml',
            "Chaque jour à 8 h et 20 h, à partir du lundi 28 décembre, jusqu'au vendredi 1er janvier inclus",
          ),
        ],
      );
      expect(tasks(course(DateTime(2027, 1, 3)), from: from, until: until), isEmpty);
      expect(
        tasks(course(DateTime(2026, 12, 20), DateTime(2026, 12, 25)), from: from, until: until),
        isEmpty,
      );
    });

    test('says which days, when it skips some', () {
      final from = DateTime(2026, 12, 26);
      final until = DateTime(2026, 12, 29);
      expect(
        tasks(course(DateTime(2026, 12, 21), null, 2), from: from, until: until).single.$2,
        'Un jour sur deux à 8 h et 20 h, à partir du dimanche 27 décembre',
      );
      expect(
        tasks(course(DateTime(2026, 12, 21), null, null, [1, 4]), from: from, until: until).single.$2,
        'Lundi et jeudi à 8 h et 20 h',
      );
      // Saturday to Tuesday: none of them is a Friday.
      expect(tasks(course(DateTime(2026, 12, 21), null, null, [5]), from: from, until: until), isEmpty);
    });
  });
}
