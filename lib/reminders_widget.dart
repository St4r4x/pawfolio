import 'dart:convert';

import 'package:flutter/services.dart';

import 'date_only.dart';
import 'doses.dart';
import 'formatting.dart';
import 'reminders.dart';

/// More than the largest widget can show, to say how many are left out.
const _kept = 30;

/// The reminders on the phone's home screen, outside the app. Android only: the
/// other side is RemindersWidget.kt.
class RemindersWidget {
  const RemindersWidget();

  static const _channel = MethodChannel('pawfolio/reminders_widget');

  /// Replaces what the widget shows. Null once signed out.
  Future<void> show(List<DueItem>? items) =>
      _channel.invokeMethod('show', items == null ? null : widgetReminders(items));

  /// Whether the phone can be asked to put the widget on its home screen.
  Future<bool> get canAdd async => await _channel.invokeMethod<bool>('canAdd') ?? false;

  Future<void> add() => _channel.invokeMethod('add');
}

/// [items] as the widget reads them. It works out by itself how far away they
/// are, which changes every day.
String widgetReminders(List<DueItem> items) => jsonEncode([
  for (final item in items.take(_kept))
    {
      'label': item.title,
      'pet': item.petName,
      'date': dateOnly(item.dueDate),
      'time': item.time == null ? null : timeLabel(item.time!),
      'appointment': item.isAppointment,
      // What the widget says from tomorrow on, until the app is opened again.
      if (item.course case final course?) ...{
        'daily': timesLabel(course.doseTimes),
        'last_day': course.lastDay == null ? null : dateOnly(course.lastDay!),
      },
    },
]);
