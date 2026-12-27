import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../doses.dart';
import '../error_message.dart';
import '../notifications/notice_tap.dart';
import '../notifications/reminder_scheduler.dart';
import '../reminders.dart';
import '../reminders_widget.dart';
import 'care_routines_provider.dart';
import 'current_user_id_provider.dart';
import 'food_bags_provider.dart';
import 'notices_provider.dart';
import 'offline_provider.dart';
import 'outbox_provider.dart';
import 'reminder_sync_provider.dart';
import 'reminders_provider.dart';
import 'reminders_widget_provider.dart';
import 'treatments_provider.dart';

/// Sends what was noted without a connection, then brings the notifications and the widget up
/// to date with what the household did in the meantime. The phone asks for it while the app is
/// closed. Returns whether there is nothing left to send.
///
/// The server has [patience] to answer a phone that was asleep, everything included: after less
/// than a minute, Android stops what the app does out of sight.
Future<bool> checkOnHousehold(
  ProviderContainer container, {
  Duration patience = const Duration(seconds: 15),
}) => _withReminders(container, (latest, publish) async {
  if (await container.read(currentUserIdProvider.future) == null) {
    await publish(null);
    return true;
  }
  final outbox = container.read(outboxProvider);
  final until = DateTime.now().add(patience);
  Duration left() => until.difference(DateTime.now());

  // Goes on by itself past that, for as long as the phone lets it.
  await outbox.sendAll().timeout(left(), onTimeout: () {});
  List<DueItem>? items;
  try {
    items = await latest().timeout(left());
    // Someone who looks at the screen is shown a copy after a moment. Here, nobody is waiting,
    // and only what is new matters.
    while (container.read(copyDateProvider) != null && !left().isNegative) {
      await Future<void>.delayed(const Duration(seconds: 1));
      items = await latest().timeout(left());
    }
  } on TimeoutException {
    // As without an answer.
  }
  if (items != null) {
    if (container.read(copyDateProvider) == null) {
      await publish(items);
    } else {
      // The phone announces what the copy says already. Doing it all again could only be
      // stopped halfway, and lose some of it.
      await planNextCheck(
        container.read(remindersWidgetProvider),
        items,
        await container.read(noticesProvider.future),
      );
    }
  }
  return (await outbox.waiting()).isEmpty;
});

/// Runs [action] with what gives the reminders as they are now, and what hands them over to
/// the widget and to the notifications.
Future<T> _withReminders<T>(
  ProviderContainer container,
  Future<T> Function(
    Future<List<DueItem>> Function() latest,
    Future<void> Function(List<DueItem>? items) publish,
  )
  action,
) async {
  // Without someone listening, a provider that waits for another one never gets it.
  final listening = container.listen(upcomingRemindersProvider, (_, _) {});
  Future<List<DueItem>> latest() {
    if (!container.read(upcomingRemindersProvider).isLoading) {
      container
        ..invalidate(foodBagsProvider)
        ..invalidate(upcomingRemindersProvider);
    }
    return container.read(upcomingRemindersProvider.future);
  }

  Future<void> publish(List<DueItem>? items) async => publishReminders(
    container.read(remindersWidgetProvider),
    container.read(reminderSchedulerProvider),
    items,
    await container.read(noticesProvider.future),
  );

  try {
    return await action(latest, publish);
  } finally {
    listening.close();
  }
}

/// Notes that what a button of the widget is about was given, as the same button in the app
/// does, then updates the widget and the notifications. There may be no screen to say
/// anything on: the widget does, from what is returned.
Future<WidgetTick> tickFromWidget(
  ProviderContainer container,
  String subject,
) => _withReminders(container, (latest, publish) async {
  try {
    if (await container.read(currentUserIdProvider.future) == null) {
      await publish(null);
      return WidgetTick.done;
    }
    final tap = NoticeTap.parse(action: NoticeAction.done.name, payload: subject);
    if (tap == null) return WidgetTick.failed;
    final items = await latest();
    final item = items.where(tap.isAbout).firstOrNull;
    // Without it, someone else has dealt with it: the widget only has to hear of it.
    if (item != null && !await _settle(container, item)) return WidgetTick.failed;
    await publish(await latest().catchError((Object _) => [...items]..remove(item)));
    return WidgetTick.done;
  } catch (error) {
    // Tells the problems page about those that are the app's own.
    errorMessage(error);
    return isUnreachable(error) ? WidgetTick.offline : WidgetTick.failed;
  }
});

/// False for what takes a form.
Future<bool> _settle(ProviderContainer container, DueItem item) async {
  if (!settlesInOneTap(item)) return false;
  if ((item.course, item.dose) case (final course?, final dose?)) {
    await setGiven(container, course, dose, given: true);
    return true;
  }
  if (item.routine case final routine?) {
    await setDone(container, routine, done: true);
    return true;
  }
  final repository = container.read(treatmentsRepositoryProvider);
  final last = (await repository.fetchForPet(
    item.petId,
  )).firstWhere((treatment) => treatment.id == item.recordId);
  // It would start again for days: that is worth a look at the form.
  if (last.isCourse) return false;
  await repository.renew(
    last.id,
    renewedTreatment(last, id: const Uuid().v4(), doneOn: DateTime.now()),
  );
  container.invalidate(treatmentsProvider(item.petId));
  return true;
}
