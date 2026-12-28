import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/outbox_reports.dart';
import 'package:pawfolio/repositories/change.dart';

void main() {
  test('says who else noted a dose, and what to do', () {
    final change = Change.fromJson({
      ...Change.give({'treatment_id': 't1', 'day': '2020-05-02', 'number': 0}).toJson(),
      'at': '2020-05-02T08:05:00',
    })!;
    String report({Map<String, String> names = const {}, String? course = 'Cardalis'}) =>
        twiceReport(
          change,
          (by: 'u2', at: DateTime(2020, 5, 2, 8, 12), sitter: null),
          course: course,
          petName: 'Rex',
          names: names,
        );
    expect(
      report(names: {'u1': 'toi', 'u2': 'Alix'}),
      'Cardalis, pour Rex : noté par toi le 2 mai à 8 h 05, et aussi noté par Alix le '
      '2 mai à 8 h 12. Si la dose a vraiment été donnée deux fois, appelle ton véto.',
    );
    // Someone who left the household, or a treatment that was deleted.
    expect(report(course: null), startsWith('Une prise, pour Rex : noté par toi'));
  });

  test('says what the server refused', () {
    String subject(Change change, {Map<String, dynamic>? record, String? petName = 'Rex'}) =>
        refusedReport(change, record: record, petName: petName).split(' : ').first;

    expect(
      subject(Change.put('weight_entries', {'recorded_at': '2020-05-02'})),
      'Pesée du 2 mai, pour Rex',
    );
    expect(
      subject(
        Change.update('vaccinations', {'snoozed_until': '2020-05-02'}, {'id': 'v1'}),
        record: {'name': 'Rage'},
      ),
      'Vaccin « Rage », pour Rex',
    );
    expect(
      subject(Change.give({'treatment_id': 't1'}), record: {'name': 'Cardalis'}),
      'Prise de « Cardalis », pour Rex',
    );
    expect(subject(Change.delete('vet_visits', {'id': 'r1'}), petName: null), 'Rendez-vous');
    expect(subject(Change.put('moments', {'kind': 'meal'})), 'Repas, pour Rex');
    expect(subject(Change.put('moments', {'kind': 'walk'})), 'Sortie, pour Rex');
    expect(
      subject(Change.update('care_routines', {'done_on': '2020-05-02'}, {'id': 'c1'})),
      'Soin courant, pour Rex',
    );
    expect(subject(Change.update('pets', {'habits': 'Dort'}, {'id': 'p1'})), 'Fiche, pour Rex');
  });
}
