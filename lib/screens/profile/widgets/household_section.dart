import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../error_message.dart';
import '../../../providers/current_user_id_provider.dart';
import '../../../providers/household_provider.dart';
import '../../../providers/text_sharer_provider.dart';
import '../../../repositories/household_repository.dart';
import '../../../widgets/app_form_sheet.dart';
import '../../../widgets/confirm_dialog.dart';
import '../../../widgets/labeled_field.dart';
import '../../../widgets/person_avatar.dart';
import '../../../widgets/record_tile.dart';

/// Who the user shares their pets with, and how to start or stop.
class HouseholdSection extends ConsumerWidget {
  const HouseholdSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final household = ref.watch(householdProvider);
    final userId = ref.watch(currentUserIdProvider).value;
    return TileCard(
      tiles: switch (household) {
        AsyncValue(value: final people?) when people.length > 1 => [
          for (final person in people)
            ListTile(
              leading: PersonAvatar(firstName: person.firstName),
              title: Text(
                person.userId == userId
                    ? 'Toi'
                    : person.firstName ?? 'Sans prénom',
              ),
            ),
          const _InviteTile(),
          const _LeaveTile(),
        ],
        AsyncValue(hasValue: true) => const [
          _InviteTile(details: 'Vous suivrez tous vos animaux ensemble.'),
          _JoinTile(),
        ],
        AsyncError(:final error) => [
          ListTile(
            leading: const Icon(Icons.refresh),
            title: const Text('Réessayer'),
            subtitle: Text(errorMessage(error)),
            onTap: () => ref.invalidate(householdProvider),
          ),
        ],
        _ => const [
          ListTile(leading: Icon(Icons.group_outlined), title: Text('Chargement…')),
        ],
      },
    );
  }
}

/// Asks the server for a code, then shows it.
class _InviteTile extends ConsumerStatefulWidget {
  const _InviteTile({this.details});

  final String? details;

  @override
  ConsumerState<_InviteTile> createState() => _InviteTileState();
}

class _InviteTileState extends ConsumerState<_InviteTile> {
  bool _busy = false;

  Future<void> _invite() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final code = await ref.read(householdRepositoryProvider).invite();
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => _InvitationSheet(invitationLabel(code)),
      );
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(error))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListTile(
    enabled: !_busy,
    leading: const Icon(Icons.person_add_alt_outlined),
    title: const Text("Inviter quelqu'un"),
    subtitle: switch (widget.details) {
      final details? => Text(details),
      null => null,
    },
    onTap: _invite,
  );
}

class _InvitationSheet extends ConsumerWidget {
  const _InvitationSheet(this.code);

  final String code;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Inviter dans ton foyer', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              'La personne qui entre ce code verra tous tes animaux et pourra compléter leur '
              'carnet. Toi, tu verras les siens.',
              style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 20),
            DecoratedBox(
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          code,
                          // Read out letter by letter.
                          semanticsLabel: code.split('').join(' '),
                          style: theme.textTheme.headlineMedium!.copyWith(letterSpacing: 2),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.copy_outlined),
                      tooltip: 'Copier le code',
                      onPressed: () => Clipboard.setData(ClipboardData(text: code)),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Valable deux jours, pour une seule personne.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => ref.read(textSharerProvider)(
                'Rejoins mon foyer sur Pawfolio pour suivre nos animaux ensemble.\n'
                "Dans l'application : Profil, puis « Rejoindre un foyer ».\n"
                'Ton code : $code (valable deux jours)',
              ),
              child: const Text('Envoyer le code'),
            ),
          ],
        ),
      ),
    );
  }
}

class _JoinTile extends StatelessWidget {
  const _JoinTile();

  @override
  Widget build(BuildContext context) => ListTile(
    leading: const Icon(Icons.group_outlined),
    title: const Text('Rejoindre un foyer'),
    subtitle: const Text("Avec le code qu'on t'a envoyé."),
    onTap: () async {
      final messenger = ScaffoldMessenger.of(context);
      if (await showFormSheet(context, const JoinHouseholdForm())) {
        messenger.showSnackBar(
          const SnackBar(content: Text("C'est fait : vos animaux sont maintenant partagés.")),
        );
      }
    },
  );
}

class JoinHouseholdForm extends StatefulWidget {
  const JoinHouseholdForm({super.key});

  @override
  State<JoinHouseholdForm> createState() => _JoinHouseholdFormState();
}

class _JoinHouseholdFormState extends State<JoinHouseholdForm> {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  String? _validate() => _code.text.replaceAll(RegExp('[^0-9A-Za-z]'), '').length == 8
      ? null
      : 'Vérifie le code : il compte 8 lettres et chiffres.';

  Future<void> _save(ProviderContainer container) async {
    await container.read(householdRepositoryProvider).join(_code.text);
    refreshHousehold(container);
  }

  @override
  Widget build(BuildContext context) => AppFormSheet(
    title: 'Rejoindre un foyer',
    validate: _validate,
    onSave: _save,
    action: 'Rejoindre',
    fields: [
      Text(
        'Tu verras les animaux du foyer, et ses membres verront les tiens. Chacun peut compléter '
        'leur carnet. Tu peux partir quand tu veux.',
        style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
      LabeledField(
        label: 'Code',
        child: TextField(
          controller: _code,
          autocorrect: false,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(hintText: 'ABCD-EFGH'),
        ),
      ),
    ],
  );
}

class _LeaveTile extends ConsumerWidget {
  const _LeaveTile();

  Future<void> _leave(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final confirmed = await confirmDeletion(
      context,
      title: 'Quitter le foyer ?',
      message:
          'Tu garderas les animaux que tu as ajoutés, avec tout leur carnet. Tu ne verras plus '
          'ceux des autres, et ils ne verront plus les tiens.',
      action: 'Quitter',
    );
    if (!confirmed) return;
    try {
      await container.read(householdRepositoryProvider).leave();
      refreshHousehold(container);
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(error))));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => ListTile(
    leading: const Icon(Icons.group_remove_outlined),
    title: const Text('Quitter le foyer'),
    onTap: () => _leave(context),
  );
}
