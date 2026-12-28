/// What can be noted several times a day about a pet, by its name in the database.
enum MomentKind {
  meal('Repas'),
  walk('Sortie');

  const MomentKind(this.label);

  final String label;

  /// Nobody takes a cat out.
  static List<MomentKind> of(String species) => [meal, if (species == 'dog') walk];
}

/// When a pet was fed or taken out, and by whom.
class Moment {
  const Moment({
    required this.id,
    required this.petId,
    required this.kind,
    required this.at,
    this.by,
    this.sitter,
  });

  final String id;
  final String petId;
  final MomentKind kind;
  final DateTime at;

  /// The id of whoever noted it. Null once they have deleted their account.
  final String? by;

  /// What whoever looks after the pet for a while is called, when it was them: they have no
  /// account.
  final String? sitter;

  Moment movedTo(DateTime at) =>
      Moment(id: id, petId: petId, kind: kind, at: at, by: by, sitter: sitter);

  /// What to call whoever noted it, with the [names] of the household by id. Someone who left
  /// has none any more.
  String? notedBy(Map<String, String> names) => names[by] ?? sitter;

  static Moment? fromJson(Map<String, dynamic> json) =>
      switch (MomentKind.values.asNameMap()[json['kind']]) {
        // From a later version of the app.
        null => null,
        final kind => Moment(
          id: json['id'] as String,
          petId: json['pet_id'] as String,
          kind: kind,
          at: DateTime.parse(json['happened_at'] as String).toLocal(),
          by: json['noted_by'] as String?,
          sitter: json['sitter'] as String?,
        ),
      };

  Map<String, dynamic> toJson() => {
    'id': id,
    'pet_id': petId,
    'kind': kind.name,
    'happened_at': at.toUtc().toIso8601String(),
    'noted_by': by,
    'sitter': sitter,
  };
}
