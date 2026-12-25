import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app_config.dart';
import '../../error_message.dart';
import '../../providers/account_provider.dart';
import '../../providers/app_version_provider.dart';
import '../../providers/first_name_provider.dart';
import '../../providers/link_opener_provider.dart';
import '../../providers/reminders_widget_provider.dart';
import '../../providers/theme_mode_provider.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/brand_logo.dart';
import '../../widgets/choice_chips.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/person_avatar.dart';
import '../../widgets/record_tile.dart';
import 'widgets/first_name_form.dart';
import 'widgets/household_section.dart';
import 'widgets/notices_section.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final version = ref.watch(appVersionProvider).value;
    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          const _Identity(),
          const _SectionTitle('Foyer'),
          const HouseholdSection(),
          const _SectionTitle('Notifications'),
          const NoticesSection(),
          const _SectionTitle('Apparence'),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: ChoiceChips<ThemeMode>(
                options: const {
                  ThemeMode.system: 'Système',
                  ThemeMode.light: 'Clair',
                  ThemeMode.dark: 'Sombre',
                },
                value: ref.watch(themeModeProvider),
                onChanged: ref.read(themeModeProvider.notifier).setThemeMode,
              ),
            ),
          ),
          if (ref.watch(canAddWidgetProvider).value ?? false) ...[
            const _SectionTitle('Widget'),
            TileCard(
              tiles: [
                ListTile(
                  leading: const Icon(Icons.widgets_outlined),
                  title: const Text("Rappels sur l'écran d'accueil"),
                  subtitle: const Text('Ce qui est à faire, sans ouvrir Pawfolio'),
                  trailing: const Icon(Icons.add, size: 20),
                  onTap: () => ref.read(remindersWidgetProvider).add(),
                ),
              ],
            ),
          ],
          const _SectionTitle('À propos'),
          TileCard(
            tiles: [
              if (AppConfig.privacyPolicyUrl.isNotEmpty) const _PrivacyPolicyTile(),
              ListTile(
                leading: const Icon(Icons.description_outlined),
                title: const Text('Licences des logiciels utilisés'),
                trailing: const _Chevron(),
                onTap: () => showLicensePage(
                  context: context,
                  useRootNavigator: true,
                  applicationName: 'Pawfolio',
                  applicationVersion: version,
                  applicationIcon: const Padding(
                    padding: EdgeInsets.all(12),
                    child: BrandLogo(),
                  ),
                ),
              ),
            ],
          ),
          const _SectionTitle('Compte'),
          const TileCard(tiles: [_SignOutTile(), _DeleteAccountTile()]),
          if (version != null)
            Padding(
              padding: const EdgeInsets.only(top: 24),
              child: Text(
                'Pawfolio $version',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 28, bottom: 10),
    child: Semantics(
      header: true,
      child: Text(title, style: Theme.of(context).textTheme.titleLarge),
    ),
  );
}

class _Chevron extends StatelessWidget {
  const _Chevron();

  @override
  Widget build(BuildContext context) => Icon(
    Icons.chevron_right,
    size: 20,
    color: Theme.of(context).colorScheme.onSurfaceVariant,
  );
}

/// Who is signed in.
class _Identity extends ConsumerWidget {
  const _Identity();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final firstName = ref.watch(firstNameProvider).value;
    final email = ref.watch(emailProvider).value;
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: PersonAvatar(firstName: firstName, radius: 26),
        title: Text(firstName ?? 'Ajoute ton prénom'),
        subtitle: email == null ? null : Text(email),
        trailing: Icon(
          Icons.edit_outlined,
          size: 20,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          semanticLabel: 'Modifier',
        ),
        onTap: () => showFormSheet(context, FirstNameForm(firstName: firstName)),
      ),
    );
  }
}

class _PrivacyPolicyTile extends ConsumerWidget {
  const _PrivacyPolicyTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) => ListTile(
    leading: const Icon(Icons.lock_outline),
    title: const Text('Politique de confidentialité'),
    trailing: const _Chevron(),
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

class _SignOutTile extends StatelessWidget {
  const _SignOutTile();

  @override
  Widget build(BuildContext context) => ListTile(
    leading: const Icon(Icons.logout),
    title: const Text('Se déconnecter'),
    onTap: () async {
      try {
        await Supabase.instance.client.auth.signOut();
      } catch (error) {
        // This device has forgotten the session anyway: only the server hasn't
        // heard about it.
        debugPrint('Could not end the session on the server: $error');
      }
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
    final confirmed = await confirmDeletion(
      context,
      title: 'Supprimer ton compte ?',
      message:
          'Tes animaux, leur historique, leurs photos et leurs documents seront supprimés '
          'pour toujours, y compris pour ton foyer. Pour en garder une copie, exporte leurs '
          'fiches avant.',
      action: 'Supprimer mon compte',
    );
    if (!confirmed || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final account = ref.read(accountRepositoryProvider);
    setState(() => _busy = true);
    try {
      await account.delete();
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
