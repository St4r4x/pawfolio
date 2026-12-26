import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../error_message.dart';
import '../providers/calendar_feed_provider.dart';
import '../providers/link_opener_provider.dart';
import '../providers/push_provider.dart';
import 'confirm_dialog.dart';

/// Offers to follow the reminders in the phone's calendar, where a browser can't send
/// notifications.
class CalendarTile extends ConsumerStatefulWidget {
  const CalendarTile({this.onClose, super.key});

  /// Adds a cross that hides the tile.
  final VoidCallback? onClose;

  @override
  ConsumerState<CalendarTile> createState() => _CalendarTileState();
}

class _CalendarTileState extends ConsumerState<CalendarTile> {
  bool _busy = false;

  Future<void> _open() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      // The file has to be there before the phone looks for it.
      await ref.read(calendarFeedProvider.notifier).start();
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(error))));
      return;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const _CalendarSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final started = ref.watch(calendarFeedProvider).value != null;
    return ListTile(
      enabled: !_busy,
      leading: _busy
          ? const SizedBox.square(
              dimension: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.event_available_outlined),
      title: Text(started ? 'Rappels dans ton calendrier' : 'Recevoir les rappels'),
      subtitle: Text(
        started
            ? 'Ils se mettent à jour tout seuls'
            : 'Dans le calendrier de ton téléphone, avec une alerte',
      ),
      trailing: switch (widget.onClose) {
        final onClose? => IconButton(
          icon: const Icon(Icons.close, size: 20),
          tooltip: 'Ne plus proposer',
          onPressed: onClose,
        ),
        null => Icon(
          Icons.chevron_right,
          size: 20,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      },
      onTap: _open,
    );
  }
}

class _CalendarSheet extends ConsumerWidget {
  const _CalendarSheet();

  Future<void> _subscribe(BuildContext context, WidgetRef ref, Uri link) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(linkOpenerProvider)(link);
    } catch (error) {
      debugPrint('$error');
      messenger.showSnackBar(
        const SnackBar(content: Text("Aucun calendrier ne s'est ouvert. Copie plutôt le lien.")),
      );
    }
  }

  Future<void> _stop(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final feed = ref.read(calendarFeedProvider.notifier);
    final confirmed = await confirm(
      context,
      title: 'Ne plus recevoir les rappels ?',
      message:
          "Ton calendrier ne les recevra plus. Retires-y aussi l'abonnement « Pawfolio », "
          'pour effacer ceux qui y sont déjà.',
      action: 'Arrêter',
    );
    if (!confirmed) return;
    try {
      await feed.stop();
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(error))));
    }
    if (navigator.mounted) navigator.pop();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final path = ref.watch(calendarFeedProvider).value;
    // Stopped: the sheet is on its way out.
    if (path == null) return const SizedBox.shrink();
    final link = ref.watch(calendarRepositoryProvider).link(path);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Tes rappels dans ton calendrier', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              ref.watch(pushProvider).value == PushState.on
                  ? 'Pawfolio te prévient déjà par des notifications. Avec les alertes de ton '
                        "calendrier, tu l'es deux fois : tu peux arrêter celles-ci."
                  : "Ici, Pawfolio ne peut pas t'envoyer de notification. Ton calendrier, si : "
                        'abonne-toi une fois, et il suivra tes rappels.',
              style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => _subscribe(context, ref, link),
              child: const Text('Ajouter à mon calendrier'),
            ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: () {
                // For the other calendars, which want a web address.
                Clipboard.setData(ClipboardData(text: '${link.replace(scheme: 'https')}'));
                Navigator.of(context).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Lien copié')),
                );
              },
              child: const Text('Copier le lien'),
            ),
            TextButton(
              onPressed: () => _stop(context, ref),
              child: const Text('Arrêter'),
            ),
            const SizedBox(height: 12),
            Text(
              'Après un changement, ton calendrier peut mettre quelques heures à suivre. '
              'Garde le lien pour toi : il montre tes rappels à qui le connaît.',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
