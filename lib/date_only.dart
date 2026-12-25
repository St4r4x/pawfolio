import 'package:flutter/material.dart' show TimeOfDay;

String dateOnly(DateTime date) => date.toIso8601String().split('T').first;

/// "08:30"
String timeOnly(TimeOfDay time) =>
    '${'${time.hour}'.padLeft(2, '0')}:${'${time.minute}'.padLeft(2, '0')}';

/// Reads "08:30:00", as the database writes it.
TimeOfDay? parseTime(String? text) => switch (text?.split(':')) {
  [final hour, final minute, ...] => TimeOfDay(hour: int.parse(hour), minute: int.parse(minute)),
  _ => null,
};
