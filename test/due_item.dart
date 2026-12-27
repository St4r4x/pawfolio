import 'package:flutter/material.dart' show TimeOfDay;
import 'package:pawfolio/reminders.dart';

/// A reminder with only what a test cares about.
DueItem dueItem(
  String label,
  DateTime dueDate, {
  String petId = 'p1',
  String petName = 'Rex',
  ReminderSource source = ReminderSource.vaccination,
  String? recordId,
  TimeOfDay? time,
  String? amount,
}) => DueItem(
  petId: petId,
  petName: petName,
  label: label,
  dueDate: dueDate,
  source: source,
  recordId: recordId ?? '$petId, $label, $dueDate',
  time: time,
  amount: amount,
);

/// Today at midnight, [days] later.
DateTime inDays(int days) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day + days);
}
