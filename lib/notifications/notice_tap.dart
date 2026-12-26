import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../date_only.dart';
import '../doses.dart';
import '../models/treatment.dart';
import '../reminders.dart';

/// The buttons of a notification.
enum NoticeAction { done, postpone }

/// What a notification announced: a reminder, and which dose for a treatment over
/// several days.
typedef NoticeSubject = ({ReminderSource source, String recordId, GivenDose? dose});

/// A button tapped on a notification, and the reminders it was about: several doses can
/// be due at once.
class NoticeTap {
  const NoticeTap(this.action, this.subjects);

  final NoticeAction action;
  final List<NoticeSubject> subjects;

  /// What a notification about [items] keeps with it, to be read by [parse].
  static String payloadOf(Iterable<({DueItem item, Dose? dose})> announced) => jsonEncode([
    for (final (:item, :dose) in announced)
      {
        'source': item.source.json,
        'record': item.recordId,
        if (dose != null) ...{'day': dateOnly(dose.day), 'number': dose.number},
      },
  ]);

  /// Null when the notification itself was tapped, rather than one of its buttons.
  static NoticeTap? parse({String? action, String? payload}) {
    final tapped = NoticeAction.values.where((value) => value.name == action).firstOrNull;
    if (tapped == null || payload == null) return null;
    try {
      final subjects = switch (jsonDecode(payload)) {
        final List<dynamic> several => several,
        // Scheduled by an older version of the app.
        final one => [one],
      };
      return NoticeTap(tapped, [
        for (final json in subjects.cast<Map<String, dynamic>>())
          (
            source: ReminderSource.fromJson(json['source'])!,
            recordId: json['record'] as String,
            dose: switch (json) {
              {'day': final String day, 'number': final int number} => (
                day: DateTime.parse(day),
                number: number,
              ),
              _ => null,
            },
          ),
      ]);
    } catch (error) {
      debugPrint('Could not tell what a notification was about: $error');
      return null;
    }
  }

  /// Whether [item] is what was announced. The next dose of the same treatment is not:
  /// ticking it instead would skip it.
  bool isAbout(DueItem item) => subjects.any(
    (subject) =>
        item.source == subject.source &&
        item.recordId == subject.recordId &&
        switch ((item.dose, subject.dose)) {
          (null, null) => true,
          (final due?, final announced?) =>
            due.number == announced.number && dateOnly(due.day) == dateOnly(announced.day),
          _ => false,
        },
  );
}

/// The last button tapped on a notification, until the reminders page deals with it.
class NoticeTapNotifier extends Notifier<NoticeTap?> {
  @override
  NoticeTap? build() => null;

  void set(NoticeTap? tap) => state = tap;
}

final noticeTapProvider = NotifierProvider<NoticeTapNotifier, NoticeTap?>(NoticeTapNotifier.new);
