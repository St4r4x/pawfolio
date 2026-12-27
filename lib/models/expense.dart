import '../date_only.dart';

/// What money goes to, by its name in the database.
enum ExpenseKind {
  /// These have records of their own, with a price: they are never saved as expenses.
  visit('Vétérinaire', isRecord: true),
  vaccination('Vaccins', isRecord: true),
  treatment('Traitements', isRecord: true),

  food('Alimentation'),
  insurance('Assurance'),
  grooming('Toilettage'),
  sitting('Garde'),
  training('Éducation'),
  gear('Accessoires'),

  /// Anything else, told in the label. Also what a later version of the app may add.
  other('Autres');

  const ExpenseKind(this.label, {this.isRecord = false});

  final String label;
  final bool isRecord;

  static final choices = [
    for (final kind in values)
      if (!kind.isRecord) kind,
  ];
}

/// Money spent on a pet, besides what its health records say.
class Expense {
  const Expense({
    required this.id,
    required this.petId,
    required this.date,
    required this.kind,
    required this.price,
    this.reimbursed,
    this.label,
  });

  final String id;
  final String petId;
  final DateTime date;
  final ExpenseKind kind;

  /// In euros.
  final double price;

  /// How much of [price] the insurance gave back.
  final double? reimbursed;

  /// "Croquettes 12 kg"
  final String? label;

  factory Expense.fromJson(Map<String, dynamic> json) => Expense(
    id: json['id'] as String,
    petId: json['pet_id'] as String,
    date: DateTime.parse(json['spent_on'] as String),
    kind: ExpenseKind.choices.asNameMap()[json['kind']] ?? ExpenseKind.other,
    price: (json['price'] as num).toDouble(),
    reimbursed: (json['reimbursed'] as num?)?.toDouble(),
    label: json['label'] as String?,
  );

  Map<String, dynamic> toInsertJson() => {
    'id': id,
    'pet_id': petId,
    'spent_on': dateOnly(date),
    'kind': kind.name,
    'price': price,
    'reimbursed': reimbursed,
    'label': label,
  };
}
