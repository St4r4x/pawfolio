import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../notifications/reminder_scheduler.dart';
import '../providers/notices_provider.dart';
import 'ready_sheet.dart';

/// Says what notifications are for, before Android asks about them: on its own, its
/// question comes out of nowhere, and a hasty "no" is hard to take back.
Future<void> askAboutNotices(WidgetRef ref) async {
  final question = ref.read(noticesQuestionProvider.notifier);
  final navigator = rootNavigatorKey.currentState;
  if (navigator == null) return question.postpone();
  var busy = false;
  navigator.popUntil((route) {
    busy = route is PopupRoute;
    return true;
  });
  // Someone is filling in a form.
  if (busy) return question.postpone();

  final messenger = ScaffoldMessenger.of(navigator.context);
  final container = ProviderScope.containerOf(navigator.context, listen: false);
  final wanted = await showModalBottomSheet<bool>(
    context: navigator.context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const _Question(),
  );
  await question.close();
  if (wanted ?? false) await allowNotices(messenger, container);
}

/// Has Android ask the user. Once refused twice, it no longer does, without a word: only
/// its settings can help then.
Future<void> allowNotices(ScaffoldMessengerState messenger, ProviderContainer container) async {
  final scheduler = container.read(reminderSchedulerProvider);
  var allowed = false;
  try {
    allowed = await scheduler.askForPermission();
  } catch (error) {
    debugPrint('Could not ask to send notifications: $error');
  }
  container.invalidate(noticesAllowedProvider);
  if (allowed) return;
  messenger
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: const Text('Les notifications restent bloquées.'),
        duration: const Duration(seconds: 6),
        persist: false,
        action: SnackBarAction(label: 'Réglages', onPressed: scheduler.openPhoneSettings),
      ),
    );
}

class _Question extends StatelessWidget {
  const _Question();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: CircleAvatar(
                radius: 28,
                backgroundColor: theme.colorScheme.primaryContainer,
                foregroundColor: theme.colorScheme.onPrimaryContainer,
                child: const Icon(Icons.notifications_active_outlined, size: 28),
              ),
            ),
            const SizedBox(height: 16),
            Semantics(
              header: true,
              child: Text('On te prévient le moment venu ?', style: theme.textTheme.titleLarge),
            ),
            const SizedBox(height: 8),
            Text(
              'Une notification quand un vaccin ou un traitement est à faire, à l\'heure de chaque '
              'prise, et la veille d\'un rendez-vous. Rien d\'autre.',
              style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Oui, préviens-moi'),
            ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Pas maintenant'),
            ),
            const SizedBox(height: 8),
            Text(
              'Android te demandera ensuite ton accord. Les heures se règlent dans Profil.',
              style: theme.textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

/// Warns that nothing will be announced. Takes no room when notifications are allowed.
class NoticesBlocked extends ConsumerWidget {
  const NoticesBlocked({this.margin = EdgeInsets.zero, super.key});

  final EdgeInsets margin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(noticesAllowedProvider).value != false) return const SizedBox.shrink();
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: margin,
      child: Card(
        color: colors.primaryContainer,
        elevation: 0,
        child: ListTile(
          leading: Icon(Icons.notifications_off_outlined, color: colors.onPrimaryContainer),
          title: const Text('Notifications bloquées'),
          subtitle: const Text(
            'Ce téléphone ne te préviendra de rien. Touche ici pour les autoriser.',
          ),
          onTap: () => allowNotices(
            ScaffoldMessenger.of(context),
            ProviderScope.containerOf(context, listen: false),
          ),
        ),
      ),
    );
  }
}
