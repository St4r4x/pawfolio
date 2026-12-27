import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../error_message.dart';
import '../../../formatting.dart';
import '../../../providers/backup_provider.dart';
import '../../../providers/pets_provider.dart';
import '../../../widgets/app_form_sheet.dart';
import 'restore_form.dart';

/// Everything in the account, in a file to keep somewhere safe.
class BackupTile extends ConsumerStatefulWidget {
  const BackupTile({super.key});

  @override
  ConsumerState<BackupTile> createState() => _BackupTileState();
}

class _BackupTileState extends ConsumerState<BackupTile> {
  bool _busy = false;

  /// Of the photos and documents. Null before they are counted.
  (int, int)? _progress;

  Future<void> _save() async {
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() => _busy = true);
    void tell(String message) => messenger.showSnackBar(SnackBar(content: Text(message)));
    try {
      if ((await container.read(petsProvider.future)).isEmpty) {
        return tell("Il n'y a encore aucun animal à sauvegarder.");
      }
      final lost = await makeBackup(
        container,
        onProgress: (done, total) {
          if (mounted) setState(() => _progress = total == 0 ? null : (done, total));
        },
      );
      if (lost == null) return;
      tell(switch (lost) {
        0 => 'Ta sauvegarde est prête.',
        1 => 'Ta sauvegarde est prête, sauf un fichier que le serveur ne retrouve plus.',
        _ => 'Ta sauvegarde est prête, sauf $lost fichiers que le serveur ne retrouve plus.',
      });
    } catch (error) {
      tell(errorMessage(error));
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _progress = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final last = ref.watch(lastBackupProvider).value;
    return ListTile(
      enabled: !_busy,
      leading: _busy ? const _Spinner() : const Icon(Icons.inventory_2_outlined),
      title: Text(_busy ? 'Sauvegarde…' : 'Sauvegarder'),
      subtitle: Text(
        switch (_progress) {
          (final done, final total) => 'Photos et documents : $done sur $total',
          _ when last != null => 'La dernière date du ${fullDate(last)}',
          _ => 'Tout, avec les photos et les documents',
        },
      ),
      onTap: _save,
    );
  }
}

/// Takes back what such a file has and the account no longer does.
class RestoreTile extends ConsumerStatefulWidget {
  const RestoreTile({super.key});

  @override
  ConsumerState<RestoreTile> createState() => _RestoreTileState();
}

class _RestoreTileState extends ConsumerState<RestoreTile> {
  bool _busy = false;

  Future<void> _restore() async {
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    void setBusy(bool busy) {
      if (mounted) setState(() => _busy = busy);
    }

    try {
      final backup = await openBackup(container, onChosen: () => setBusy(true));
      if (backup == null) return;
      if (!mounted) return await backup.close();
      if (backup.restoration.isEmpty) {
        await backup.close();
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Il ne te manque rien : tout ce que contient cette sauvegarde est déjà là.'),
          ),
        );
        return;
      }
      setBusy(false);
      // The form closes the backup: it can still be busy with it once out of sight.
      await showFormSheet(context, RestoreForm(backup: backup));
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(error))));
    } finally {
      setBusy(false);
    }
  }

  @override
  Widget build(BuildContext context) => ListTile(
    enabled: !_busy,
    leading: _busy ? const _Spinner() : const Icon(Icons.settings_backup_restore),
    title: Text(_busy ? 'Lecture…' : 'Remettre une sauvegarde'),
    subtitle: const Text('Pour retrouver ce qui te manque'),
    onTap: _restore,
  );
}

class _Spinner extends StatelessWidget {
  const _Spinner();

  @override
  Widget build(BuildContext context) => const SizedBox.square(
    dimension: 24,
    child: CircularProgressIndicator(strokeWidth: 2),
  );
}
