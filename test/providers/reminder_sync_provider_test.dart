import 'dart:async';

import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/notices.dart';
import 'package:pawfolio/notifications/notice_tap.dart';
import 'package:pawfolio/notifications/reminder_scheduler.dart';
import 'package:pawfolio/providers/current_user_id_provider.dart';
import 'package:pawfolio/providers/notices_provider.dart';
import 'package:pawfolio/providers/reminder_sync_provider.dart';
import 'package:pawfolio/providers/reminders_provider.dart';
import 'package:pawfolio/providers/reminders_widget_provider.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/reminders_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../due_item.dart';

class _FakeScheduler implements ReminderScheduler {
  final runs = <List<String>>[];
  Map<NoticeKind, NoticeTimes>? times;
  bool fails = false;

  bool isAllowed = true;

  @override
  Future<bool> get allowed async => isAllowed;

  @override
  Future<void> init({required void Function(NoticeTap? tap) onOpened}) async {}

  @override
  Future<bool> scheduleAll(
    List<DueItem> items,
    Map<NoticeKind, NoticeTimes> notices, {
    bool seen = true,
  }) async {
    runs.add([for (final item in items) item.label]);
    times = notices;
    if (fails) throw StateError('no notification plugin');
    return items.isNotEmpty;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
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

  final checks = <DateTime?>[];

  @override
  Future<void> checkAt(DateTime? at) async => checks.add(at);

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
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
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
    // What the household does is looked at every day while someone is signed in.
    expect(widget.checks, [isNotNull, isNotNull, null]);
    expect(widget.checks.first!.difference(DateTime.now()).inHours, 23);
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

  test('schedules again when the times change', () async {
    userIds.add('user-a');
    await pumpEventQueue();
    expect(scheduler.times?[NoticeKind.care]?.label, 'Le jour même vers 9 h');

    await container
        .read(noticesProvider.notifier)
        .change(NoticeKind.care, const NoticeTimes(dayBefore: TimeOfDay(hour: 20, minute: 0)));
    await pumpEventQueue();

    expect(scheduler.runs, [['Rage'], ['Rage']]);
    expect(scheduler.times?[NoticeKind.care]?.label, 'La veille vers 20 h');
  });

  group('the question about notifications', () {
    bool asked() => container.read(noticesQuestionProvider);

    test('waits until there is something to announce', () async {
      scheduler.isAllowed = false;
      reminders.clear();
      userIds.add('user-a');
      await pumpEventQueue();
      expect(asked(), isFalse);

      reminders.add(dueItem('Rage', DateTime(2030)));
      container.invalidate(upcomingRemindersProvider);
      await pumpEventQueue();
      expect(asked(), isTrue);
    });

    test('is not asked when they are allowed already', () async {
      userIds.add('user-a');
      await pumpEventQueue();
      expect(asked(), isFalse);
    });

    test('is only answered once, but can wait', () async {
      scheduler.isAllowed = false;
      userIds.add('user-a');
      await pumpEventQueue();
      final question = container.read(noticesQuestionProvider.notifier)..postpone();
      expect(asked(), isFalse);
      container.invalidate(upcomingRemindersProvider);
      await pumpEventQueue();
      expect(asked(), isTrue);

      await question.close();
      container.invalidate(upcomingRemindersProvider);
      await pumpEventQueue();
      expect(asked(), isFalse);
    });
  });

  test('a scheduling failure does not break the app', () async {
    scheduler.fails = true;
    widget.fails = true;
    userIds.add('user-a');
    await pumpEventQueue();
    expect(scheduler.runs, hasLength(1));
  });
}
