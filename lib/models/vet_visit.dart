import 'package:flutter/material.dart' show TimeOfDay;

import '../date_only.dart';
import '../formatting.dart';

class VetVisit {
  const VetVisit({
    required this.id,
    required this.petId,
    required this.visitDate,
    required this.reason,
    this.time,
    this.notes,
    this.vetId,
    this.price,
    this.reimbursed,
  });

  final String id;
  final String petId;
  final DateTime visitDate;

  /// Null when it isn't known, as for most past visits.
  final TimeOfDay? time;
  final String reason;
  final String? notes;

  /// One of the user's favorite vets.
  final String? vetId;

  /// In euros.
  final double? price;

  /// How much of [price] the insurance gave back.
  final double? reimbursed;

  factory VetVisit.fromJson(Map<String, dynamic> json) => VetVisit(
        id: json['id'] as String,
        petId: json['pet_id'] as String,
        visitDate: DateTime.parse(json['visit_date'] as String),
        time: parseTime(json['visit_time'] as String?),
        reason: json['reason'] as String,
        notes: json['notes'] as String?,
        vetId: json['vet_id'] as String?,
        price: (json['price'] as num?)?.toDouble(),
        reimbursed: (json['reimbursed'] as num?)?.toDouble(),
      );

  bool isOver({DateTime? now}) => isAppointmentOver(visitDate, time, now: now);

  /// What to ask the vet: until then, that is what [notes] are for, one line each.
  List<String> get questions => [
    for (final line in (notes ?? '').split('\n'))
      // As written by those who make their own lists.
      if (line.replaceFirst(RegExp(r'^\s*[-•*]\s+'), '').trim() case final question
          when question.isNotEmpty)
        question,
  ];

  Map<String, dynamic> toInsertJson() => {
        'id': id,
        'pet_id': petId,
        'visit_date': dateOnly(visitDate),
        'visit_time': time == null ? null : timeOnly(time!),
        'reason': reason,
        'notes': notes,
        'vet_id': vetId,
        'price': price,
        'reimbursed': reimbursed,
      };
}

/// Whether an appointment on [day] is over: an hour after its [time], for it to stay at hand
/// in the waiting room. Without a time, the next day.
bool isAppointmentOver(DateTime day, TimeOfDay? time, {DateTime? now}) {
  final at = now ?? DateTime.now();
  return time == null
      ? daysUntil(day, now: at) < 0
      : !DateTime(day.year, day.month, day.day, time.hour + 1, time.minute).isAfter(at);
}

/// What the past visits of a [year] cost, or null when none has a price. An appointment to
/// come isn't paid yet.
double? spentIn(int year, Iterable<VetVisit> visits, {DateTime? now}) {
  final prices = [
    for (final visit in visits)
      if (visit.visitDate.year == year && visit.isOver(now: now))
        ?visit.price,
  ];
  return prices.isEmpty ? null : prices.reduce((a, b) => a + b);
}
