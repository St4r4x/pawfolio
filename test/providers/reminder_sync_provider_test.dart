import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/notifications/reminder_scheduler.dart';
import 'package:pawfolio/providers/current_user_id_provider.dart';
import 'package:pawfolio/providers/reminder_sync_provider.dart';
import 'package:pawfolio/providers/reminders_provider.dart';
import 'package:pawfolio/providers/reminders_widget_provider.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/reminders_widget.dart';

import '../due_item.dart';

class _FakeScheduler implements ReminderScheduler {
  final runs = <List<String>>[];
  bool fails = false;

  @override
  Future<void> init({required VoidCallback onOpened}) async {}

  @override
  Future<void> scheduleAll(List<DueItem> items) async {
    runs.add([for (final item in items) item.label]);
    if (fails) throw StateError('no notification plugin');
  }
}

class _FakeWidget implements RemindersWidget {
  /// The labels shown each time, or null when signed out.
  final shown = <List<String>?>[];
  bool fails = false;

  @override
  Future<void> show(List<DueItem>? items) async {
    shown.add(items == null ? null : [for (final item in items) item.label]);
    if (fails) throw PlatformException(code: 'x');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late StreamController<String?> userIds;
  late _FakeScheduler scheduler;
  late _FakeWidget widget;
  late List<DueItem> reminders;
  late ProviderContainer container;

  setUp(() {
    userIds = StreamController<String?>.broadcast();
    scheduler = _FakeScheduler();
    widget = _FakeWidget();
    reminders = [dueItem('Rage', DateTime(2030))];
    container = ProviderContainer(
      overrides: [
        currentUserIdProvider.overrideWith((ref) => userIds.stream),
        reminderSchedulerProvider.overrideWithValue(scheduler),
        remindersWidgetProvider.overrideWithValue(widget),
        upcomingRemindersProvider.overrideWith((ref) async => [...reminders]),
      ],
    );
    addTearDown(userIds.close);
    addTearDown(container.dispose);
    container.listen(reminderSyncProvider, (_, _) {});
  });

  test('leaves scheduled notifications alone until the session is known', () async {
    await pumpEventQueue();
    expect(scheduler.runs, isEmpty);
    expect(widget.shown, isEmpty);
  });

  test('schedules on sign-in, reschedules when reminders change, clears on sign-out', () async {
    userIds.add('user-a');
    await pumpEventQueue();
    expect(scheduler.runs, [['Rage']]);

    reminders.add(dueItem('Milbemax', DateTime(2031)));
    container.invalidate(upcomingRemindersProvider);
    await pumpEventQueue();
    expect(scheduler.runs, [['Rage'], ['Rage', 'Milbemax']]);

    userIds.add(null);
    await pumpEventQueue();
    expect(scheduler.runs.last, isEmpty);
    expect(widget.shown, [['Rage'], ['Rage', 'Milbemax'], null]);
  });

  test('never schedules the previous account\'s reminders for the next one', () async {
    var fails = false;
    final switching = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        currentUserIdProvider.overrideWith((ref) => userIds.stream),
        reminderSchedulerProvider.overrideWithValue(scheduler),
        remindersWidgetProvider.overrideWithValue(widget),
        upcomingRemindersProvider.overrideWith((ref) async {
          ref.watch(currentUserIdProvider);
          if (fails) throw Exception('offline');
          return reminders;
        }),
      ],
    );
    addTearDown(switching.dispose);
    container.dispose();
    switching.listen(reminderSyncProvider, (_, _) {});
    userIds.add('user-a');
    await pumpEventQueue();
    expect(scheduler.runs.last, ['Rage']);

    fails = true;
    userIds.add(null);
    await pumpEventQueue();
    userIds.add('user-b');
    await pumpEventQueue();

    expect(scheduler.runs.last, isEmpty);
  });

  test('a scheduling failure does not break the app', () async {
    scheduler.fails = true;
    widget.fails = true;
    userIds.add('user-a');
    await pumpEventQueue();
    expect(scheduler.runs, hasLength(1));
  });
}
