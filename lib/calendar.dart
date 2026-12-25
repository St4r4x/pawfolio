import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'models/vet_visit.dart';

final phoneCalendarProvider = Provider((ref) => const PhoneCalendar());

/// The calendar app of the phone. Android only: the other side is MainActivity.kt.
class PhoneCalendar {
  const PhoneCalendar();

  static const _channel = MethodChannel('pawfolio/calendar');

  /// Opens a new event already filled in. The user has the last word: Pawfolio
  /// can't read the calendar, nor write to it. Returns false without a calendar app.
  Future<bool> add(VetVisit visit, {required String petName, String? place}) async {
    final VetVisit(visitDate: date, :time) = visit;
    return await _channel.invokeMethod<bool>('add', {
          'title': '${visit.reason} ($petName)',
          'place': place,
          'notes': visit.notes,
          'all_day': time == null,
          // Android wants whole days in UTC, wherever the phone is.
          'start': (time == null
                  ? DateTime.utc(date.year, date.month, date.day)
                  : DateTime(date.year, date.month, date.day, time.hour, time.minute))
              .millisecondsSinceEpoch,
        }) ??
        false;
  }
}
