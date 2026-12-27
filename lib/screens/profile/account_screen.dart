import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../browser.dart';
import '../../error_message.dart';
import '../../outbox_reports.dart';
import '../../providers/account_provider.dart';
import '../../providers/calendar_feed_provider.dart';
import '../../providers/outbox_provider.dart';
import '../../providers/push_provider.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/record_tile.dart';
import 'widgets/password_form.dart';
import 'widgets/profile_page.dart';

/// How to sign in, and how to leave.
class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  static Future<void> _changePassword(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    if (!await showFormSheet(context, const PasswordForm())) return;
    messenger.showSnackBar(const SnackBar(content: Text('Ton mot de passe a changé.')));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => ProfilePage(
    title: 'Compte',
    children: [
      TileCard(
        tiles: [
          if (ref.watch(accountRepositoryProvider).hasPassword)
            ListTile(
              leading: const Icon(Icons.password),
              title: const Text('Changer de mot de passe'),
              onTap: () => _changePassword(context),
            ),
          const _SignOutTile(),
        ],
      ),
      // Apart: nobody should come across it on the way out.
      const SizedBox(height: 28),
      const TileCard(tiles: [_DeleteAccountTile()]),
    ],
  );
}

/// Whoever uses this browser next has nothing to do with these reminders.
Future<void> _stopPush(ProviderContainer container) async {
  try {
    await container.read(pushProvider.notifier).stop();
  } catch (error) {
    debugPrint('Could not stop the notifications: $error');
  }
}

class _SignOutTile extends ConsumerWidget {
  const _SignOutTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) => ListTile(
    leading: const Icon(Icons.logout),
    title: const Text('Se déconnecter'),
    onTap: () async {
      final account = ref.read(accountRepositoryProvider);
      final lost = ref.read(waitingProvider);
      final confirmed = await confirm(
        context,
        title: 'Te déconnecter ?',
        message: lost > 0
            ? "Ce que tu as noté sans connexion n'est pas encore envoyé, et serait perdu : "
                  "${waitingLabel(lost)}. Attends d'avoir du réseau."
            : ref.read(browserProvider) == null
            ? "Tes animaux t'attendront dans ton compte, mais ce téléphone n'annoncera plus "
                  'leurs rappels.'
            : ref.read(calendarFeedProvider).value == null
            ? ref.read(pushProvider).value == PushState.on
                  ? "Tes animaux t'attendront dans ton compte, mais ce téléphone n'annoncera plus "
                        'leurs rappels.'
                  : "Tes animaux t'attendront dans ton compte."
            : "Tes animaux t'attendront dans ton compte. Ton calendrier garde tes rappels, "
                  'mais ne suivra plus leurs changements.',
        action: 'Me déconnecter',
        destructive: lost > 0,
      );
      if (!confirmed || !context.mounted) return;
      final container = ProviderScope.containerOf(context, listen: false);
      await _stopPush(container);
      try {
        await account.signOut();
      } catch (error) {
        // This device has forgotten the session anyway: only the server hasn't
        // heard about it.
        debugPrint('Could not end the session on the server: $error');
      }
      await forgetOutbox(container);
    },
  );
}

class _DeleteAccountTile extends ConsumerStatefulWidget {
  const _DeleteAccountTile();

  @override
  ConsumerState<_DeleteAccountTile> createState() => _DeleteAccountTileState();
}

class _DeleteAccountTileState extends ConsumerState<_DeleteAccountTile> {
  bool _busy = false;

  Future<void> _delete() async {
    final confirmed = await confirm(
      context,
      title: 'Supprimer ton compte ?',
      message:
          'Tes animaux, leur historique, leurs photos et leurs documents seront supprimés '
          'pour toujours, y compris pour ton foyer. Pour pouvoir les retrouver un jour, fais '
          "d'abord une sauvegarde.",
      action: 'Supprimer mon compte',
    );
    if (!confirmed || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final account = ref.read(accountRepositoryProvider);
    setState(() => _busy = true);
    try {
      await account.delete();
      await _stopPush(container);
      await forgetOutbox(container);
      messenger.showSnackBar(const SnackBar(content: Text('Ton compte a été supprimé.')));
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text("Ton compte n'a pas été supprimé. ${errorMessage(error)}")),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final error = Theme.of(context).colorScheme.error;
    return ListTile(
      enabled: !_busy,
      leading: _busy
          ? const SizedBox.square(
              dimension: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(Icons.delete_outline, color: error),
      title: Text(
        _busy ? 'Suppression…' : 'Supprimer mon compte',
        style: TextStyle(color: error),
      ),
      onTap: _delete,
    );
  }
}
