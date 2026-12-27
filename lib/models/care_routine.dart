import '../date_only.dart';
import '../formatting.dart';

/// What a pet's people do for it again and again, by its name in the database.
enum CareKind {
  nails(
    'Griffes',
    usual: (every: 1, unit: CareUnit.month),
    advice:
        "Coupe seulement la pointe : plus haut, la partie vivante saigne. La première fois, demande "
        'à ton véto de te montrer.',
  ),
  brushing('Brossage', usual: (every: 1, unit: CareUnit.week), species: _furry),
  teeth(
    'Dents',
    usual: (every: 2, unit: CareUnit.day),
    species: _dogOrCat,
    advice:
        'Avec un dentifrice pour animaux. Jamais le tien : il peut être toxique pour lui.',
  ),
  ears(
    'Oreilles',
    usual: (every: 2, unit: CareUnit.week),
    species: _furry,
    advice:
        'Regarde, sans coton-tige. Rouges, sales ou qui sentent fort : elles se montrent au véto '
        "avant d'être nettoyées.",
  ),
  bath(
    'Bain',
    usual: (every: 3, unit: CareUnit.month),
    species: {'dog'},
    advice: 'Avec un shampoing pour chien : le tien abîme sa peau.',
  ),
  litter('Litière', usual: (every: 1, unit: CareUnit.week), species: {'cat', 'rabbit', 'rodent'}),
  cage('Cage', usual: (every: 1, unit: CareUnit.week), species: {'rabbit', 'rodent', 'bird', 'other'}),

  /// Anything else, which has a name. Also what a later version of the app may add.
  other('Soin', usual: (every: 1, unit: CareUnit.week));

  const CareKind(this.label, {required this.usual, this.species, this.advice});

  final String label;

  /// To start from: every pet has its own.
  final CareRhythm usual;

  /// Those it makes sense for, or null for all of them.
  final Set<String>? species;

  /// What to know before doing it.
  final String? advice;

  static List<CareKind> of(String species) => [
    for (final kind in values)
      if (kind.species?.contains(species) ?? true) kind,
  ];
}

const _dogOrCat = {'dog', 'cat'};
const _furry = {'dog', 'cat', 'rabbit', 'rodent'};

/// By its name in the database.
enum CareUnit { day, week, month }

typedef CareRhythm = ({int every, CareUnit unit});

/// Those to choose from.
const List<CareRhythm> careRhythms = [
  (every: 1, unit: CareUnit.day),
  (every: 2, unit: CareUnit.day),
  (every: 1, unit: CareUnit.week),
  (every: 2, unit: CareUnit.week),
  (every: 1, unit: CareUnit.month),
  (every: 2, unit: CareUnit.month),
  (every: 3, unit: CareUnit.month),
];

extension CareRhythmLabel on CareRhythm {
  /// "Chaque semaine", or "Tous les 2 mois"
  String get label => switch (this) {
    (every: 1, unit: CareUnit.day) => 'Chaque jour',
    (every: 1, unit: CareUnit.week) => 'Chaque semaine',
    (every: 1, unit: CareUnit.month) => 'Chaque mois',
    (every: 2, unit: CareUnit.day) => 'Un jour sur deux',
    (:final every, unit: CareUnit.day) => 'Tous les $every jours',
    (:final every, unit: CareUnit.week) => 'Toutes les $every semaines',
    (:final every, unit: CareUnit.month) => 'Tous les $every mois',
  };

  /// The time after [date].
  DateTime after(DateTime date) => switch (unit) {
    CareUnit.day => DateTime(date.year, date.month, date.day + every),
    CareUnit.week => DateTime(date.year, date.month, date.day + every * 7),
    CareUnit.month => addMonths(date, every),
  };
}

/// One of the things a pet's people do for it again and again, and how often.
class CareRoutine {
  const CareRoutine({
    required this.id,
    required this.petId,
    required this.kind,
    required this.rhythm,
    required this.dueFrom,
    this.name,
    this.doneOn,
    this.doneBy,
  });

  final String id;
  final String petId;
  final CareKind kind;

  /// What it is called, for [CareKind.other].
  final String? name;
  final CareRhythm rhythm;

  /// It is never due before: the day it was added, or postponed to.
  final DateTime dueFrom;

  /// The last time, and who did it. Null when nobody knows.
  final DateTime? doneOn;
  final String? doneBy;

  String get label => name ?? kind.label;

  /// When to do it again.
  DateTime get nextOn {
    final last = doneOn;
    final due = last == null ? dueFrom : rhythm.after(last);
    return due.isBefore(dueFrom) ? dueFrom : due;
  }

  bool isDoneToday({DateTime? now}) => switch (doneOn) {
    final last? => daysUntil(last, now: now) >= 0,
    null => false,
  };

  factory CareRoutine.fromJson(Map<String, dynamic> json) => CareRoutine(
    id: json['id'] as String,
    petId: json['pet_id'] as String,
    kind: CareKind.values.asNameMap()[json['kind']] ?? CareKind.other,
    name: json['name'] as String?,
    rhythm: (
      every: json['every'] as int,
      unit: CareUnit.values.asNameMap()[json['unit']] ?? CareUnit.month,
    ),
    dueFrom: DateTime.parse(json['due_from'] as String),
    doneOn: switch (json['done_on']) {
      final String date => DateTime.parse(date),
      _ => null,
    },
    doneBy: json['done_by'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'pet_id': petId,
    'kind': kind.name,
    'name': name,
    'every': rhythm.every,
    'unit': rhythm.unit.name,
    'due_from': dateOnly(dueFrom),
    'done_on': doneOn == null ? null : dateOnly(doneOn!),
    'done_by': doneBy,
  };
}
