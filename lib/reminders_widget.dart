import 'dart:convert';

import 'package:flutter/services.dart';

import 'date_only.dart';
import 'doses.dart';
import 'formatting.dart';
import 'notifications/notice_tap.dart';
import 'reminders.dart';

/// More than the largest widget can show, to say how many are left out.
const _kept = 30;

/// How many doses of a treatment it knows the times of. After those, and without the app
/// being opened, it only says when they are given.
const _keptDoses = 8;

/// How a tap on one of its buttons went, by the names RemindersWidget.kt knows.
enum WidgetTick { done, offline, failed }

/// The reminders on the phone's home screen, and what the phone does while the app is closed.
/// Android only: the other side is RemindersWidget.kt, with ClosedApp.kt and Checks.kt.
class RemindersWidget {
  const RemindersWidget();

  static const _channel = MethodChannel('pawfolio/reminders_widget');

  /// Replaces what the widget shows. Null once signed out.
  Future<void> show(List<DueItem>? items) =>
      _channel.invokeMethod('show', items == null ? null : widgetReminders(items));

  /// Has the phone run what [listen] was given to check, at that time and no other. Never
  /// when it is null.
  Future<void> checkAt(DateTime? at) =>
      _channel.invokeMethod('checkAt', at?.millisecondsSinceEpoch);

  /// The same, the next time there is a connection.
  Future<void> sendOnceConnected() => _channel.invokeMethod('sendOnceConnected');

  /// From now on, does what the widget's buttons are for. What each one is about is written
  /// as a notification does, see [NoticeTap]. [onTick] is for those a tap is enough for,
  /// [onOpen] for the others, which open the app: one of them may just have. [onCheck] asks
  /// the server what is new, and returns whether everything is sent.
  Future<void> listen({
    required Future<WidgetTick> Function(String subject) onTick,
    required Future<bool> Function() onCheck,
    void Function(String subject)? onOpen,
  }) async {
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'tick':
          return (await onTick(call.arguments as String)).name;
        case 'check':
          return onCheck();
        case 'open':
          onOpen?.call(call.arguments as String);
      }
    });
    try {
      if (await _channel.invokeMethod<String>('ready') case final subject?) onOpen?.call(subject);
    } on MissingPluginException {
      // Not on Android.
    }
  }

  /// Whether the phone can be asked to put the widget on its home screen.
  Future<bool> get canAdd async => await _channel.invokeMethod<bool>('canAdd') ?? false;

  Future<void> add() => _channel.invokeMethod('add');
}

/// [items] as the widget reads them. It works out by itself how far away they
/// are, which changes every day.
String widgetReminders(List<DueItem> items, {DateTime? now}) => jsonEncode([
  for (final item in items.take(_kept))
    {
      'label': item.title,
      'pet': item.petName,
      'date': dateOnly(item.dueDate),
      'time': item.time == null ? null : timeLabel(item.time!),
      'appointment': item.isAppointment,
      // A few days after, it is not late as a vaccine is.
      if (item.routine != null) 'can_wait': true,
      // An appointment only has to be waited for.
      if (!item.isAppointment) ...{
        'button': doneLabel(item),
        'one_tap': settlesInOneTap(item),
        'subject': NoticeTap.payloadOf([(item: item, dose: item.dose)]),
      },
      // What the widget says from tomorrow on, until the app is opened again.
      if (item.course case final course?) ...{
        'daily': timesLabel(course.doseTimes),
        // Null for every day.
        'days': course.daysLabel,
        'last_day': course.lastDay == null ? null : dateOnly(course.lastDay!),
        'doses': [
          for (final dose in course.dosesToCome(now: now).take(_keptDoses))
            {
              'date': dateOnly(dose.day),
              'time': timeLabel(dose.time),
              'subject': NoticeTap.payloadOf([(item: item, dose: dose)]),
              'ready': dose.readyAt.toIso8601String(),
              'until': course.endOf(dose).toIso8601String(),
            },
        ],
      },
    },
]);
