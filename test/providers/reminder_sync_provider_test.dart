import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/notifications/reminder_scheduler.dart';
import 'package:pawfolio/providers/current_user_id_provider.dart';
import 'package:pawfolio/providers/reminder_sync_provider.dart';
import 'package:pawfolio/providers/reminders_provider.dart';
import 'package:pawfolio/reminders.dart';

class _FakeScheduler implements ReminderScheduler {
  final runs = <List<String>>[];
  bool fails = false;

  @override
  Future<void> init() async {}

  @override
  Future<void> scheduleAll(List<DueItem> items) async {
    runs.add([for (final item in items) item.label]);
    if (fails) throw StateError('no notification plugin');
  }
}

void main() {
  late StreamController<String?> userIds;
  late _FakeScheduler scheduler;
  late List<DueItem> reminders;
  late ProviderContainer container;

  setUp(() {
    userIds = StreamController<String?>.broadcast();
    scheduler = _FakeScheduler();
    reminders = [DueItem(petId: 'p1', petName: 'Rex', label: 'Rage', dueDate: DateTime(2030))];
    container = ProviderContainer(
      overrides: [
        currentUserIdProvider.overrideWith((ref) => userIds.stream),
        reminderSchedulerProvider.overrideWithValue(scheduler),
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
  });

  test('schedules on sign-in, reschedules when reminders change, clears on sign-out', () async {
    userIds.add('user-a');
    await pumpEventQueue();
    expect(scheduler.runs, [['Rage']]);

    reminders.add(DueItem(petId: 'p1', petName: 'Rex', label: 'Milbemax', dueDate: DateTime(2031)));
    container.invalidate(upcomingRemindersProvider);
    await pumpEventQueue();
    expect(scheduler.runs, [['Rage'], ['Rage', 'Milbemax']]);

    userIds.add(null);
    await pumpEventQueue();
    expect(scheduler.runs.last, isEmpty);
  });

  test('never schedules the previous account\'s reminders for the next one', () async {
    var fails = false;
    final switching = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        currentUserIdProvider.overrideWith((ref) => userIds.stream),
        reminderSchedulerProvider.overrideWithValue(scheduler),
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
    userIds.add('user-a');
    await pumpEventQueue();
    expect(scheduler.runs, hasLength(1));
  });
}
