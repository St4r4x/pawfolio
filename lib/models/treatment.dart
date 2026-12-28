import 'package:flutter/material.dart' show TimeOfDay;

import '../date_only.dart';

/// A dose of a treatment over several days: which one of which day.
typedef GivenDose = ({DateTime day, int number});

/// Who ticked a dose, by user id, and when. Unknown for the oldest ones, and for someone
/// who deleted their account. Whoever looks after the pet for a while has none: only what they
/// are called is kept, in [sitter].
typedef DoseTick = ({String? by, DateTime? at, String? sitter});

DoseTick doseTickFromJson(Map<String, dynamic> json) => (
  by: json['given_by'] as String?,
  at: switch (json['given_at']) {
    final String at => DateTime.parse(at).toLocal(),
    _ => null,
  },
  sitter: json['sitter'] as String?,
);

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
    this.amount,
    this.doseTimes = const [],
    this.lastDay,
    this.everyDays,
    this.weekdays = const [],
    this.stock,
    this.stockPerDose = 1,
    this.price,
    this.reimbursed,
    this.given = const {},
  });

  final String id;
  final String petId;
  final String type;
  final String name;

  /// Or the first day it is, over several.
  final DateTime dateGiven;
  final DateTime? nextDueDate;

  /// When the reminder comes back, if it was postponed past [nextDueDate].
  final DateTime? snoozedUntil;
  final String? notes;
  final String? reference;

  /// How much to give at a time, as someone wrote it: "1 comprimé", "2 ml".
  final String? amount;

  /// The times it is given at, in order, when that lasts several days. Empty when it is
  /// given once. See doses.dart for what follows from it.
  final List<TimeOfDay> doseTimes;

  /// The last of these days. Null while there is no end to it.
  final DateTime? lastDay;

  /// 2 for one day out of two, from [dateGiven] on. Null when it isn't counted that way.
  final int? everyDays;

  /// The only days of the week it is given on, in order, as [DateTime.weekday] numbers
  /// them. Empty for all of them: with no [everyDays] either, it is given every day.
  final List<int> weekdays;

  /// What is left of it, in the unit of [amount]: see stock.dart. Null when nobody counts.
  /// The database takes [stockPerDose] off for each dose ticked.
  final double? stock;
  final double stockPerDose;

  /// In euros.
  final double? price;

  /// How much of [price] the insurance gave back.
  final double? reimbursed;

  /// The latest doses that were ticked, not all of them: nothing shows the others.
  final Map<GivenDose, DoseTick> given;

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
        amount: json['amount'] as String?,
        doseTimes: [
          for (final time
              in (json['dose_times'] ?? json['spaced_times']) as List<dynamic>? ?? const [])
            parseTime(time as String)!,
        ],
        lastDay: json['last_day'] == null ? null : DateTime.parse(json['last_day'] as String),
        everyDays: json['every_days'] as int?,
        weekdays: [...(json['weekdays'] as List<dynamic>? ?? const []).cast<int>()]..sort(),
        stock: (json['stock'] as num?)?.toDouble(),
        stockPerDose: (json['stock_per_dose'] as num?)?.toDouble() ?? 1,
        price: (json['price'] as num?)?.toDouble(),
        reimbursed: (json['reimbursed'] as num?)?.toDouble(),
        given: {
          for (final dose in json['treatment_doses'] as List<dynamic>? ?? const [])
            (day: DateTime.parse(dose['day'] as String), number: dose['number'] as int):
                doseTickFromJson(dose as Map<String, dynamic>),
        },
      );

  // Optional values are always sent, even null: toInsertJson is reused for
  // update(), and an omitted key would keep what the user just removed.
  Map<String, dynamic> toInsertJson() {
    final times = doseTimes.isEmpty ? null : [for (final time in doseTimes) timeOnly(time)];
    final skipsDays = everyDays != null || weekdays.isNotEmpty;
    return {
      'id': id,
      'pet_id': petId,
      'type': type,
      'name': name,
      'date_given': dateOnly(dateGiven),
      'next_due_date': nextDueDate == null ? null : dateOnly(nextDueDate!),
      'snoozed_until': snoozedUntil == null ? null : dateOnly(snoozedUntil!),
      'notes': notes,
      'reference': reference,
      'amount': amount,
      // Apart from the others: versions of the app from before take these for every day.
      'dose_times': skipsDays ? null : times,
      'spaced_times': skipsDays ? times : null,
      'every_days': everyDays,
      'weekdays': weekdays.isEmpty ? null : weekdays,
      'last_day': lastDay == null ? null : dateOnly(lastDay!),
      'stock': stock,
      'stock_per_dose': stockPerDose,
      'price': price,
      'reimbursed': reimbursed,
    };
  }
}

const treatmentTypeLabels = {
  'dewormer': 'Vermifuge',
  'antiparasitic': 'Antiparasitaire',
  'antibiotic': 'Antibiotique',
  'anti_inflammatory': 'Anti-inflammatoire',
  'supplement': 'Complément',
  'other': 'Autre',
};
