import '../date_only.dart';

/// A time when a female was in heat.
class Heat {
  const Heat({
    required this.id,
    required this.petId,
    required this.startedOn,
    this.endedOn,
    this.notes,
  });

  final String id;
  final String petId;
  final DateTime startedOn;

  /// Null while it goes on, or when nobody noted it.
  final DateTime? endedOn;
  final String? notes;

  factory Heat.fromJson(Map<String, dynamic> json) => Heat(
    id: json['id'] as String,
    petId: json['pet_id'] as String,
    startedOn: DateTime.parse(json['started_on'] as String),
    endedOn: switch (json['ended_on']) {
      final String date => DateTime.parse(date),
      _ => null,
    },
    notes: json['notes'] as String?,
  );

  Map<String, dynamic> toInsertJson() => {
    'id': id,
    'pet_id': petId,
    'started_on': dateOnly(startedOn),
    'ended_on': endedOn == null ? null : dateOnly(endedOn!),
    'notes': notes,
  };
}
