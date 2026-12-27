import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app_config.dart';
import '../../browser.dart';
import '../../error_message.dart';
import '../../export/pet_exporter.dart';
import '../../outbox_reports.dart';
import '../../providers/account_provider.dart';
import '../../providers/app_version_provider.dart';
import '../../providers/calendar_feed_provider.dart';
import '../../providers/first_name_provider.dart';
import '../../providers/link_opener_provider.dart';
import '../../providers/outbox_provider.dart';
import '../../providers/pets_provider.dart';
import '../../providers/problems_provider.dart';
import '../../providers/push_provider.dart';
import '../../providers/reminders_widget_provider.dart';
import '../../providers/theme_mode_provider.dart';
import '../../providers/whats_new_provider.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/brand_logo.dart';
import '../../widgets/choice_chips.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/person_avatar.dart';
import '../../widgets/record_tile.dart';
import '../../widgets/whats_new.dart';
import 'widgets/backup_tiles.dart';
import 'widgets/first_name_form.dart';
import 'widgets/household_section.dart';
import 'widgets/notices_section.dart';
import 'widgets/password_form.dart';
import 'widgets/problem_form.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  static Future<void> _changePassword(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    if (!await showFormSheet(context, const PasswordForm())) return;
    messenger.showSnackBar(const SnackBar(content: Text('Ton mot de passe a changé.')));
  }

  static Future<void> _tellProblem(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    if (!await showFormSheet(context, const ProblemForm())) return;
    messenger.showSnackBar(const SnackBar(content: Text('Merci ! Ton message est bien parti.')));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final version = ref.watch(appVersionProvider).value;
    final versions = ref.watch(whatsNewProvider).value ?? const [];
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
          const _SectionTitle('Aide'),
          TileCard(
            tiles: [
              ListTile(
                leading: const Icon(Icons.feedback_outlined),
                title: const Text('Signaler un problème'),
                subtitle: const Text('Une panne, un oubli, une idée'),
                trailing: const _Chevron(),
                onTap: () => _tellProblem(context),
              ),
              SwitchListTile(
                secondary: const Icon(Icons.bug_report_outlined),
                title: const Text('Signaler les plantages'),
                subtitle: const Text('Sans rien de ce que tu notes'),
                value: ref.watch(sendsProblemsProvider).value ?? true,
                onChanged: ref.read(sendsProblemsProvider.notifier).change,
              ),
            ],
          ),
          const _SectionTitle('À propos'),
          TileCard(
            tiles: [
              if (versions.isNotEmpty)
                ListTile(
                  leading: const Icon(Icons.auto_awesome_outlined),
                  title: const Text('Quoi de neuf ?'),
                  subtitle: const Text('Ce que les mises à jour ont apporté'),
                  trailing: const _Chevron(),
                  onTap: () => showWhatsNew(context, versions),
                ),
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
          const _SectionTitle('Mes données'),
          const TileCard(tiles: [BackupTile(), RestoreTile(), _ExportTile()]),
          const _SectionTitle('Compte'),
          TileCard(
            tiles: [
              if (ref.watch(accountRepositoryProvider).hasPassword)
                ListTile(
                  leading: const Icon(Icons.password),
                  title: const Text('Changer de mot de passe'),
                  trailing: const _Chevron(),
                  onTap: () => _changePassword(context),
                ),
              const _SignOutTile(),
              const _DeleteAccountTile(),
            ],
          ),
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
