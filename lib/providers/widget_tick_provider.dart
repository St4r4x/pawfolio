import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../doses.dart';
import '../error_message.dart';
import '../notifications/notice_tap.dart';
import '../notifications/reminder_scheduler.dart';
import '../reminders.dart';
import '../reminders_widget.dart';
import 'current_user_id_provider.dart';
import 'notices_provider.dart';
import 'reminder_sync_provider.dart';
import 'reminders_provider.dart';
import 'reminders_widget_provider.dart';
import 'treatments_provider.dart';

/// Notes that what a button of the widget is about was given, as the same button in the app
/// does, then updates the widget and the notifications. There may be no screen to say
/// anything on: the widget does, from what is returned.
Future<WidgetTick> tickFromWidget(ProviderContainer container, String subject) async {
  // Without someone listening, a provider that waits for another one never gets it.
  final listening = container.listen(upcomingRemindersProvider, (_, _) {});
  Future<List<DueItem>> latest() {
    if (!container.read(upcomingRemindersProvider).isLoading) {
      container.invalidate(upcomingRemindersProvider);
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
  } finally {
    listening.close();
  }
}

/// False for what takes a form.
Future<bool> _settle(ProviderContainer container, DueItem item) async {
  if (!settlesInOneTap(item)) return false;
  if ((item.course, item.dose) case (final course?, final dose?)) {
    await setGiven(container, course, dose, given: true);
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
