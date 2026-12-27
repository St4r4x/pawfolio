import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app_config.dart';
import '../../error_message.dart';
import '../../export/pet_exporter.dart';
import '../../providers/link_opener_provider.dart';
import '../../providers/pets_provider.dart';
import '../../providers/problems_provider.dart';
import '../../widgets/line_end.dart';
import '../../widgets/record_tile.dart';
import 'widgets/backup_tiles.dart';
import 'widgets/profile_page.dart';

/// What the account holds, to keep or to take elsewhere, and what leaves the phone.
class DataScreen extends ConsumerWidget {
  const DataScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ProfilePage(
    title: 'Mes données',
    children: [
      const TileCard(tiles: [BackupTile(), RestoreTile(), _ExportTile()]),
      const ProfileSectionTitle('Vie privée'),
      TileCard(
        tiles: [
          SwitchListTile(
            secondary: const Icon(Icons.bug_report_outlined),
            title: const Text('Signaler les plantages'),
            subtitle: const Text('Sans rien de ce que tu notes'),
            value: ref.watch(sendsProblemsProvider).value ?? true,
            onChanged: ref.read(sendsProblemsProvider.notifier).change,
          ),
          if (AppConfig.privacyPolicyUrl.isNotEmpty) const _PrivacyPolicyTile(),
        ],
      ),
    ],
  );
}

/// Everything the user wrote, to read it or to take it somewhere else.
class _ExportTile extends ConsumerStatefulWidget {
  const _ExportTile();

  @override
  ConsumerState<_ExportTile> createState() => _ExportTileState();
}

class _ExportTileState extends ConsumerState<_ExportTile> {
  bool _busy = false;

  Future<void> _export() async {
    final messenger = ScaffoldMessenger.of(context);
    final export = ref.read(allPetsExporterProvider);
    setState(() => _busy = true);
    try {
      final pets = await ref.read(petsProvider.future);
      if (pets.isEmpty) {
        messenger.showSnackBar(
          const SnackBar(content: Text("Il n'y a encore aucun animal à exporter.")),
        );
      } else {
        await export(pets);
      }
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(error))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListTile(
    enabled: !_busy,
    leading: _busy
        ? const SizedBox.square(
            dimension: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : const Icon(Icons.download_outlined),
    title: Text(_busy ? 'Préparation…' : 'Exporter les carnets'),
    subtitle: const Text('En PDF, à lire ou à imprimer'),
    onTap: _export,
  );
}

class _PrivacyPolicyTile extends ConsumerWidget {
  const _PrivacyPolicyTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) => ListTile(
    leading: const Icon(Icons.lock_outline),
    title: const Text('Politique de confidentialité'),
    trailing: const LineEnd.outside(),
    onTap: () async {
      final messenger = ScaffoldMessenger.of(context);
      try {
        await ref.read(linkOpenerProvider)(Uri.parse(AppConfig.privacyPolicyUrl));
      } catch (error) {
        debugPrint('$error');
        messenger.showSnackBar(
          const SnackBar(content: Text("Impossible d'ouvrir la page.")),
        );
      }
    },
  );
}
