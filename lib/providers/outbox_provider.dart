import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/treatment.dart';
import '../outbox_reports.dart';
import '../repositories/change.dart';
import '../repositories/outbox.dart';
import 'current_user_id_provider.dart';
import 'household_provider.dart';
import 'offline_provider.dart';
import 'reminders_widget_provider.dart';

/// How often to try again while something is waiting and the app is open.
const _retryEvery = Duration(seconds: 30);

/// How many things were noted that the server hasn't heard of.
class WaitingNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void report(int count) {
    if (count > state) unawaited(_sendOnceConnected());
    state = count;
  }

  /// The app may be closed by the time the connection is back.
  Future<void> _sendOnceConnected() async {
    try {
      await ref.read(remindersWidgetProvider).sendOnceConnected();
    } on MissingPluginException {
      // Not on Android.
    } on PlatformException catch (error) {
      debugPrint('Could not wait for a connection: $error');
    }
  }
}

final waitingProvider = NotifierProvider<WaitingNotifier, int>(WaitingNotifier.new);

final Provider<Outbox> outboxProvider = Provider((ref) {
  // What it leads to depends on this provider: only the container can refresh it.
  final container = ref.container;
  Future<Map<String, dynamic>?> find(String table, Object? id) =>
      container.read(offlineCopiesProvider).find(table, id);

  /// The record that [change] is about, and the name of its pet.
  Future<(Map<String, dynamic>?, String?)> subjectOf(Change change) async {
    if (change.table == 'pets') {
      final pet = await find('pets', change.match['id']);
      return (pet, pet?['name'] as String?);
    }
    final record = change.table == Change.dosesTable
        ? await find('treatments', change.match['treatment_id'])
        : await find(change.table, change.match['id'] ?? change.values['id']);
    final petId = record?['pet_id'] ?? change.values['pet_id'] ?? change.match['pet_id'];
    return (record, (await find('pets', petId))?['name'] as String?);
  }

  return Outbox(
    userId: () => Supabase.instance.client.auth.currentUser?.id,
    send: (change) => sendChange(Supabase.instance.client, change),
    isOffline: () => container.read(offlineCopiesProvider).isOffline,
    onCount: (count) => container.read(waitingProvider.notifier).report(count),
    onSent: (change) => container.read(offlineCopiesProvider).made(change),
    onTwice: (change, tick) async {
      try {
        await container.read(householdProvider.future);
      } catch (error) {
        debugPrint('Could not load the household: $error');
      }
      final (record, petName) = await subjectOf(change);
      await container
          .read(outboxReportsProvider.notifier)
          .add(
            twiceReport(
              change,
              doseTickFromJson(tick),
              course: record?['name'] as String?,
              petName: petName,
              names: container.read(householdNamesProvider),
            ),
          );
    },
    onRefused: (change, error) async {
      debugPrint('Refused by the server: $error');
      final (record, petName) = await subjectOf(change);
      await container
          .read(outboxReportsProvider.notifier)
          .add(refusedReport(change, record: record, petName: petName));
    },
    onCaughtUp: () => refreshEverything(container.invalidate),
  );
});

/// Leaves nothing behind of what was noted without a connection, for whoever uses the phone
/// next. To call when the user leaves for good: signed out by the server, they will be back,
/// and it can wait for them.
Future<void> forgetOutbox(ProviderContainer container) async {
  await container.read(outboxReportsProvider.notifier).clear();
  await container.read(outboxProvider).clear();
}

/// Tries again every now and then while something is waiting, and when the user comes back
/// to the app. Watched by the app's root widget.
final outboxRetryProvider = Provider<void>((ref) {
  if (!ref.watch(waitingProvider.select((count) => count > 0))) return;
  void retry() => ref.read(outboxProvider).sendAll().ignore();
  final timer = Timer.periodic(_retryEvery, (_) => retry());
  final listener = AppLifecycleListener(onShow: retry);
  ref
    ..onDispose(timer.cancel)
    ..onDispose(listener.dispose);
});

/// What didn't go as expected with what was noted without a connection, until the user has
/// read it: it may be found out while nobody is looking.
class OutboxReports extends AsyncNotifier<List<String>> {
  @override
  Future<List<String>> build() async {
    final key = _keyOf(await ref.watch(currentUserIdProvider.future));
    if (key == null) return const [];
    return (await SharedPreferences.getInstance()).getStringList(key) ?? const [];
  }

  static const _prefix = 'outbox_reports/';

  static String? _keyOf(String? userId) => userId == null ? null : '$_prefix$userId';

  Future<void> add(String report) async => _keep([...await future, report]);

  Future<void> markAsRead() => _keep(const []);

  /// Those of every user of this phone.
  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    for (final key in prefs.getKeys().where((key) => key.startsWith(_prefix)).toList()) {
      await prefs.remove(key);
    }
    if (ref.mounted) state = const AsyncData([]);
  }

  Future<void> _keep(List<String> reports) async {
    final key = _keyOf(await ref.read(currentUserIdProvider.future));
    if (key == null) return;
    final prefs = await SharedPreferences.getInstance();
    await (reports.isEmpty ? prefs.remove(key) : prefs.setStringList(key, reports));
    if (ref.mounted) state = AsyncData(reports);
  }
}

final outboxReportsProvider = AsyncNotifierProvider<OutboxReports, List<String>>(
  OutboxReports.new,
);
