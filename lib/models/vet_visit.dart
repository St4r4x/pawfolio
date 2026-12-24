import '../date_only.dart';

class VetVisit {
  const VetVisit({
    required this.id,
    required this.petId,
    required this.visitDate,
    required this.reason,
    this.notes,
    this.vetId,
  });

  final String id;
  final String petId;
  final DateTime visitDate;
  final String reason;
  final String? notes;

  /// One of the user's favorite vets.
  final String? vetId;

  factory VetVisit.fromJson(Map<String, dynamic> json) => VetVisit(
        id: json['id'] as String,
        petId: json['pet_id'] as String,
        visitDate: DateTime.parse(json['visit_date'] as String),
        reason: json['reason'] as String,
        notes: json['notes'] as String?,
        vetId: json['vet_id'] as String?,
      );

  Map<String, dynamic> toInsertJson() => {
        'id': id,
        'pet_id': petId,
        'visit_date': dateOnly(visitDate),
        'reason': reason,
        'notes': notes,
        'vet_id': vetId,
      };
}
