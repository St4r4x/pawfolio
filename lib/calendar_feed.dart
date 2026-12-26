import 'dart:convert';

import 'doses.dart';
import 'formatting.dart';
import 'models/treatment.dart';
import 'notices.dart';
import 'reminders.dart';

/// [items] as a calendar (RFC 5545) that a phone can subscribe to: that is how an
/// iPhone announces reminders, since a web page can't plan a notification.
///
/// Times are written without a time zone: 8 in the morning is 8 wherever the phone is,
/// as in the app.
String calendarFeed(
  List<DueItem> items,
  Map<NoticeKind, NoticeTimes> notices, {
  required DateTime now,
}) {
  final lines = [
    'BEGIN:VCALENDAR',
    'VERSION:2.0',
    'PRODID:-//Pawfolio//FR',
    'CALSCALE:GREGORIAN',
    'METHOD:PUBLISH',
    'X-WR-CALNAME:Pawfolio',
    'X-APPLE-CALENDAR-COLOR:#A13D26',
    // How often to look for changes. The phone does as it likes.
    'REFRESH-INTERVAL;VALUE=DURATION:PT1H',
    'X-PUBLISHED-TTL:PT1H',
    for (final item in items) ..._events(item, notices, now: now),
    'END:VCALENDAR',
  ];
  return [for (final line in lines) '${_folded(line)}\r\n'].join();
}

Iterable<String> _events(
  DueItem item,
  Map<NoticeKind, NoticeTimes> notices, {
  required DateTime now,
}) sync* {
  final id = '${item.source.json}-${item.recordId}';
  final title = '${item.petName} : ${item.title}';

  // A treatment over several days: the same time on each of its days, without waiting for
  // the app to be opened again.
  if (item.course case final course?) {
    final next = <int, Dose>{};
    final days = switch (course) {
      Treatment(:final everyDays?) => 'FREQ=DAILY;INTERVAL=$everyDays',
      Treatment(weekdays: [_, ...] && final weekdays) =>
        'FREQ=WEEKLY;BYDAY=${[for (final day in weekdays) _weekdays[day - 1]].join(',')}',
      _ => 'FREQ=DAILY',
    };
    // One more day than those already given or too late.
    for (final dose in course.dosesToCome(now: now).take(course.doseTimes.length * 2)) {
      next.putIfAbsent(dose.number, () => dose);
    }
    for (final MapEntry(key: number, value: dose) in next.entries) {
      yield* _event(
        id: '$id-$number',
        title: title,
        now: now,
        start: 'DTSTART:${_time(dose.at)}',
        length: 'DURATION:PT15M',
        rule: switch (course.lastDay) {
          null => 'RRULE:$days',
          final last => 'RRULE:$days;UNTIL=${_day(last)}T235959',
        },
        alarms: const [Duration.zero],
      );
    }
    return;
  }

  final kind = item.isAppointment ? NoticeKind.appointment : NoticeKind.care;
  final time = item.isAppointment ? item.time : null;
  // What there is to buy goes on the next day it is announced: once needed, it is too late.
  final on = item.announcedOn.where((day) => daysUntil(day, now: now) >= 0).firstOrNull;
  final DateTime(:year, :month, day: number) = on ?? item.dueDate;
  final day = DateTime(year, month, number);
  final start = time == null
      ? day
      : DateTime(day.year, day.month, day.day, time.hour, time.minute);
  yield* _event(
    id: id,
    title: title,
    now: now,
    start: time == null ? 'DTSTART;VALUE=DATE:${_day(day)}' : 'DTSTART:${_time(start)}',
    length: time == null ? 'DURATION:P1D' : 'DURATION:PT30M',
    // As read on a clock: the hour lost or won in between is not to be counted.
    alarms: [
      for (final at in (notices[kind] ?? kind.usual).on(day, time: time))
        _onTheClock(at).difference(_onTheClock(start)),
    ],
  );
}

Iterable<String> _event({
  required String id,
  required String title,
  required DateTime now,
  required String start,
  required String length,
  required List<Duration> alarms,
  String? rule,
}) => [
  'BEGIN:VEVENT',
  'UID:$id@pawfolio',
  'DTSTAMP:${_time(now.toUtc())}Z',
  start,
  length,
  ?rule,
  'SUMMARY:${_escaped(title)}',
  // Doesn't say that the user is busy.
  'TRANSP:TRANSPARENT',
  for (final alarm in alarms) ...[
    'BEGIN:VALARM',
    'ACTION:DISPLAY',
    'DESCRIPTION:${_escaped(title)}',
    'TRIGGER:${_duration(alarm)}',
    'END:VALARM',
  ],
  'END:VEVENT',
];

const _weekdays = ['MO', 'TU', 'WE', 'TH', 'FR', 'SA', 'SU'];

DateTime _onTheClock(DateTime at) =>
    DateTime.utc(at.year, at.month, at.day, at.hour, at.minute);

String _day(DateTime date) =>
    '${'${date.year}'.padLeft(4, '0')}${_twoDigits(date.month)}${_twoDigits(date.day)}';

String _time(DateTime at) =>
    '${_day(at)}T${_twoDigits(at.hour)}${_twoDigits(at.minute)}${_twoDigits(at.second)}';

String _twoDigits(int number) => '$number'.padLeft(2, '0');

String _duration(Duration duration) {
  final minutes = duration.inMinutes.abs();
  return '${duration.isNegative ? '-' : ''}PT${minutes ~/ 60}H${minutes % 60}M';
}

String _escaped(String text) => text
    .replaceAll(r'\', r'\\')
    .replaceAll(';', r'\;')
    .replaceAll(',', r'\,')
    .replaceAll(RegExp(r'\r\n|\r|\n'), r'\n');

/// Lines hold 75 bytes at most, and go on after a space. An accent takes two bytes,
/// which must stay together.
String _folded(String line) {
  final folded = StringBuffer();
  var bytes = 0;
  for (final character in line.runes.map(String.fromCharCode)) {
    final size = utf8.encode(character).length;
    if (bytes + size > 75) {
      folded.write('\r\n ');
      bytes = 1;
    }
    folded.write(character);
    bytes += size;
  }
  return folded.toString();
}
