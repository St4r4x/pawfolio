import '../date_only.dart';

class Treatment {
  const Treatment({
    required this.id,
    required this.petId,
    required this.type,
    required this.name,
    required this.dateGiven,
    this.nextDueDate,
    this.snoozedUntil,
    this.notes,
    this.reference,
  });

  final String id;
  final String petId;
  final String type;
  final String name;
  final DateTime dateGiven;
  final DateTime? nextDueDate;

  /// When the reminder comes back, if it was postponed past [nextDueDate].
  final DateTime? snoozedUntil;
  final String? notes;
  final String? reference;

  factory Treatment.fromJson(Map<String, dynamic> json) => Treatment(
        id: json['id'] as String,
        petId: json['pet_id'] as String,
        type: json['type'] as String,
        name: json['name'] as String,
        dateGiven: DateTime.parse(json['date_given'] as String),
        nextDueDate: json['next_due_date'] == null ? null : DateTime.parse(json['next_due_date'] as String),
        snoozedUntil: json['snoozed_until'] == null ? null : DateTime.parse(json['snoozed_until'] as String),
        notes: json['notes'] as String?,
        reference: json['reference'] as String?,
      );

  // Optional values are always sent, even null: toInsertJson is reused for
  // update(), and an omitted key would keep what the user just removed.
  Map<String, dynamic> toInsertJson() => {
        'id': id,
        'pet_id': petId,
        'type': type,
        'name': name,
        'date_given': dateOnly(dateGiven),
        'next_due_date': nextDueDate == null ? null : dateOnly(nextDueDate!),
        'snoozed_until': snoozedUntil == null ? null : dateOnly(snoozedUntil!),
        'notes': notes,
        'reference': reference,
      };
}
