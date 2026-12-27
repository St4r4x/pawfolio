import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../backup/backup.dart';
import '../../../formatting.dart';
import '../../../providers/backup_provider.dart';
import '../../../widgets/app_form_sheet.dart';
import '../../../widgets/pet_avatar.dart';

/// Which pets of [backup] to take back.
class RestoreForm extends StatefulWidget {
  const RestoreForm({required this.backup, super.key});

  final OpenedBackup backup;

  @override
  State<RestoreForm> createState() => _RestoreFormState();
}

class _RestoreFormState extends State<RestoreForm> {
  Restoration get _restoration => widget.backup.restoration;

  /// A pet that is still there may have been tidied up on purpose: that is for the user to say.
  late final _chosen = {
    for (final pet in _restoration.pets)
      if (pet.isNew) pet.id,
  };

  bool _busy = false;

  /// Of the photos and documents.
  (int, int)? _progress;

  @override
  void dispose() {
    // Otherwise, once that is done.
    if (!_busy) widget.backup.close().ignore();
    super.dispose();
  }

  Future<void> _restore(ProviderContainer container) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await widget.backup.restore(
        container,
        [
          for (final pet in _restoration.pets)
            if (_chosen.contains(pet.id)) pet,
        ],
        onProgress: (done, total) {
          if (mounted) setState(() => _progress = total == 0 ? null : (done, total));
        },
      );
      messenger.showSnackBar(const SnackBar(content: Text('Ta sauvegarde est remise.')));
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _progress = null;
        });
      } else {
        unawaited(widget.backup.close());
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppFormSheet(
      title: 'Remettre une sauvegarde',
      action: 'Remettre',
      validate: () =>
          _chosen.isEmpty && _restoration.vets.isEmpty ? 'Choisis au moins un animal.' : null,
      onSave: _restore,
      fields: [
        Text(
          'Elle date du ${fullDate(widget.backup.madeOn)}. Seul ce qui te manque est ajouté : ce '
          "qui est déjà dans ton compte ne change pas.",
        ),
        Column(
          children: ListTile.divideTiles(
            context: context,
            tiles: [
              for (final pet in _restoration.pets)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  key: ValueKey(pet.id),
                  secondary: PetAvatar(species: pet.species),
                  title: Text(pet.name),
                  subtitle: Text(_whatIsMissing(pet)),
                  value: _chosen.contains(pet.id),
                  enabled: !_busy && !pet.isComplete,
                  onChanged: (chosen) =>
                      setState(() => chosen! ? _chosen.add(pet.id) : _chosen.remove(pet.id)),
                ),
            ],
          ).toList(),
        ),
        if (_vets case final vets?) Text(vets, style: theme.textTheme.bodySmall),
        if (_progress case (final done, final total)) ...[
          LinearProgressIndicator(value: done / total),
          Text('Photos et documents : $done sur $total', style: theme.textTheme.bodySmall),
        ],
      ],
    );
  }

  static String _whatIsMissing(PetToRestore pet) => switch ((pet.isNew, pet.count)) {
    _ when pet.isComplete => 'Déjà là, rien ne lui manque',
    (true, 0) => 'À remettre, avec sa fiche',
    (true, 1) => 'À remettre, avec sa fiche et 1\u00a0élément',
    (true, final count) => 'À remettre, avec sa fiche et $count\u00a0éléments',
    // Only ticks.
    (false, 0) => 'Déjà là, il lui manque des prises cochées',
    (false, 1) => 'Déjà là, il lui manque 1\u00a0élément',
    (false, final count) => 'Déjà là, il lui manque $count\u00a0éléments',
  };

  String? get _vets => switch (_restoration.vets.length) {
    0 => null,
    1 => 'Avec ton vétérinaire favori : ${_restoration.vets.single['name']}.',
    final count => 'Avec tes $count vétérinaires favoris.',
  };
}
