import 'doses.dart';
import 'formatting.dart';
import 'models/treatment.dart';
import 'repositories/change.dart';

/// Says that a dose noted without a connection had been noted by someone else as well, once
/// the phone finds out: "Cardalis, pour Rex : noté par toi à 8 h 05, et noté par Alix à
/// 8 h 12." It is late for "don't give it", so what to do if it was given twice comes along.
String twiceReport(
  Change change,
  DoseTick other, {
  required String? course,
  required String? petName,
  required Map<String, String> names,
}) {
  final mine = tickLabel((by: 'me', at: change.at, sitter: null), const {'me': 'toi'})!;
  final theirs = tickLabel(other, names) ?? "noté par quelqu'un d'autre";
  return '${_forPet(course ?? 'Une prise', petName)} : $mine, et aussi $theirs. '
      'Si la dose a vraiment été donnée deux fois, appelle ton véto.';
}

/// Says that the server wants nothing of what was noted without a connection. [record] is
/// what it was about, when it isn't new.
String refusedReport(Change change, {Map<String, dynamic>? record, String? petName}) {
  final row = {...?record, ...change.values};
  String day(String field) => switch (row[field]) {
    final String date => ' du ${dayMonth(DateTime.parse(date))}',
    _ => '',
  };
  String named(String kind, String field) => switch (row[field]) {
    final String name => '$kind « $name »',
    _ => kind,
  };
  final what = switch (change.table) {
    'vaccinations' => named('Vaccin', 'name'),
    'treatments' => named('Traitement', 'name'),
    Change.dosesTable => named('Prise de', 'name'),
    'vet_visits' => named('Rendez-vous', 'reason'),
    'weight_entries' => 'Pesée${day('recorded_at')}',
    'journal_entries' => 'Journal${day('noted_on')}',
    'expenses' => 'Dépense${day('spent_on')}',
    'heats' => 'Chaleurs${day('started_on')}',
    'rations' => 'Ration',
    'care_routines' => 'Soin courant',
    'food_bags' => 'Sac de croquettes',
    'moments' => switch (row['kind']) {
      'walk' => 'Sortie',
      _ => 'Repas',
    },
    _ => 'Fiche',
  };
  return "${_forPet(what, petName)} : ça n'a pas pu être enregistré. Quelqu'un du foyer l'a "
      'peut-être supprimé entre-temps.';
}

String _forPet(String what, String? petName) => petName == null ? what : '$what, pour $petName';

/// "1 note à envoyer"
String waitingLabel(int count) => count == 1 ? '1 note à envoyer' : '$count notes à envoyer';
