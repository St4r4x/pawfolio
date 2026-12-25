import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../date_only.dart';
import '../doses.dart';
import '../models/treatment.dart';
import '../reminders.dart';

/// The buttons of a notification.
enum NoticeAction { done, postpone }

/// A button tapped on a notification, and the reminder it was about.
class NoticeTap {
  const NoticeTap(this.action, {required this.source, required this.recordId, this.dose});

  final NoticeAction action;
  final ReminderSource source;
  final String recordId;

  /// The one announced, for a treatment over several days.
  final GivenDose? dose;

  /// What a notification about [item] keeps with it, to be read by [parse].
  static String payloadOf(DueItem item, {Dose? dose}) => jsonEncode({
    'source': item.source.json,
    'record': item.recordId,
    if (dose != null) ...{'day': dateOnly(dose.day), 'number': dose.number},
  });

  /// Null when the notification itself was tapped, rather than one of its buttons.
  static NoticeTap? parse({String? action, String? payload}) {
    final tapped = NoticeAction.values.where((value) => value.name == action).firstOrNull;
    if (tapped == null || payload == null) return null;
    try {
      final json = jsonDecode(payload) as Map<String, dynamic>;
      return NoticeTap(
        tapped,
        source: ReminderSource.fromJson(json['source'])!,
        recordId: json['record'] as String,
        dose: switch (json) {
          {'day': final String day, 'number': final int number} => (
            day: DateTime.parse(day),
            number: number,
          ),
          _ => null,
        },
      );
    } catch (error) {
      debugPrint('Could not tell what a notification was about: $error');
      return null;
    }
  }

  /// Whether [item] is what was announced. The next dose of the same treatment is not:
  /// ticking it instead would skip it.
  bool isAbout(DueItem item) =>
      item.source == source &&
      item.recordId == recordId &&
      switch (item.dose) {
        null => dose == null,
        Dose(:final day, :final number) =>
          number == dose?.number && dateOnly(day) == dateOnly(dose!.day),
      };
}

/// The last button tapped on a notification, until the reminders page deals with it.
class NoticeTapNotifier extends Notifier<NoticeTap?> {
  @override
  NoticeTap? build() => null;

  void set(NoticeTap? tap) => state = tap;
}

final noticeTapProvider = NotifierProvider<NoticeTapNotifier, NoticeTap?>(NoticeTapNotifier.new);
