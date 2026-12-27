import 'date_only.dart';
import 'notices.dart';
import 'reminders.dart';

/// What to announce in a browser, where the server sends it in time: see the "push" function
/// in supabase/functions. Each part says what it is about, so that what someone else has done
/// in the meantime is left out. The times are those of this phone.
List<Map<String, dynamic>> pushNotices(
  List<DueItem> items,
  NoticeChoices notices, {
  required DateTime now,
}) {
  final planned = [
    for (final notice in noticesOf(items, notices, now: now))
      {
        'at': notice.at.toUtc().toIso8601String(),
        'until': notice.until?.toUtc().toIso8601String(),
        'title': notice.petName,
        'parts': [
          for (final (:item, :dose) in notice.announced)
            {
              ...switch (partOf((item: item, dose: dose), notice.at)) {
                (:final day, :final text) => {'day': day, 'text': text},
              },
              'pet': item.petId,
              'source': item.source.json,
              'record': item.recordId,
              'due': dateOnly(dose?.day ?? item.dueDate),
              'number': dose?.number,
              'stock': item.stock ?? item.food?.bag.leftGrams,
              // When a bag of food was last weighed up.
              if (item.food case final food?) 'since': dateOnly(food.bag.countedOn),
            },
        ],
      },
  ];
  // Better than falling silent on a treatment for life.
  if (dosesToAnnounce(items, now: now).next case final next?) {
    planned.add({
      'at': next.at.toUtc().toIso8601String(),
      'until': null,
      'title': pausedTitle,
      'parts': [
        {'day': null, 'text': pausedText},
      ],
    });
  }
  return planned;
}
