import '../date_only.dart';

class Vaccination {
  const Vaccination({
    required this.id,
    required this.petId,
    required this.name,
    required this.dateAdministered,
    this.nextDueDate,
    this.snoozedUntil,
    this.notes,
    this.vetId,
    this.price,
    this.reimbursed,
  });

  final String id;
  final String petId;
  final String name;
  final DateTime dateAdministered;
  final DateTime? nextDueDate;

  /// When the reminder comes back, if it was postponed past [nextDueDate].
  final DateTime? snoozedUntil;
  final String? notes;

  /// Who gave it, among the user's favorite vets.
  final String? vetId;

  /// In euros.
  final double? price;

  /// How much of [price] the insurance gave back.
  final double? reimbursed;

  factory Vaccination.fromJson(Map<String, dynamic> json) => Vaccination(
        id: json['id'] as String,
        petId: json['pet_id'] as String,
        name: json['name'] as String,
        dateAdministered: DateTime.parse(json['date_administered'] as String),
        nextDueDate: json['next_due_date'] == null ? null : DateTime.parse(json['next_due_date'] as String),
        snoozedUntil: json['snoozed_until'] == null ? null : DateTime.parse(json['snoozed_until'] as String),
        notes: json['notes'] as String?,
        vetId: json['vet_id'] as String?,
        price: (json['price'] as num?)?.toDouble(),
        reimbursed: (json['reimbursed'] as num?)?.toDouble(),
      );

  // Optional values are always sent, even null: toInsertJson is reused for
  // update(), and an omitted key would keep what the user just removed.
  Map<String, dynamic> toInsertJson() => {
        'id': id,
        'pet_id': petId,
        'name': name,
        'date_administered': dateOnly(dateAdministered),
        'next_due_date': nextDueDate == null ? null : dateOnly(nextDueDate!),
        'snoozed_until': snoozedUntil == null ? null : dateOnly(snoozedUntil!),
        'notes': notes,
        'vet_id': vetId,
        'price': price,
        'reimbursed': reimbursed,
      };
}
