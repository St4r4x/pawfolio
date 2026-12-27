import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../browser.dart';
import '../../formatting.dart';
import '../../notices.dart';
import '../../providers/account_provider.dart';
import '../../providers/app_version_provider.dart';
import '../../providers/backup_provider.dart';
import '../../providers/calendar_feed_provider.dart';
import '../../providers/current_user_id_provider.dart';
import '../../providers/first_name_provider.dart';
import '../../providers/household_provider.dart';
import '../../providers/notices_provider.dart';
import '../../providers/push_provider.dart';
import '../../providers/reminders_widget_provider.dart';
import '../../providers/theme_mode_provider.dart';
import '../../providers/whats_new_provider.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/brand_logo.dart';
import '../../widgets/choice_chips.dart';
import '../../widgets/line_end.dart';
import '../../widgets/person_avatar.dart';
import '../../widgets/record_tile.dart';
import '../../widgets/whats_new.dart';
import 'account_screen.dart';
import 'data_screen.dart';
import 'widgets/first_name_form.dart';
import 'widgets/household_section.dart';
import 'widgets/notices_section.dart';
import 'widgets/problem_form.dart';
import 'widgets/profile_page.dart';

/// The pages under the profile, which says in a few words what each holds.
final profileScreens = <String, Widget Function()>{
  'notifications': () => const ProfilePage(title: 'Notifications', children: [NoticesSection()]),
  'foyer': () => const ProfilePage(title: 'Foyer', children: [HouseholdSection()]),
  'donnees': () => const DataScreen(),
  'compte': () => const AccountScreen(),
};

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  static Future<void> _tellProblem(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    if (!await showFormSheet(context, const ProblemForm())) return;
    messenger.showSnackBar(const SnackBar(content: Text('Merci ! Ton message est bien parti.')));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final version = ref.watch(appVersionProvider).value;
    final versions = ref.watch(whatsNewProvider).value ?? const [];
    final lastBackup = ref.watch(lastBackupProvider).value;
    return ProfilePage(
      title: 'Profil',
      children: [
        const _Identity(),
        const SizedBox(height: 16),
        TileCard(
          tiles: [
            _PageTile(
              Icons.notifications_outlined,
              'Notifications',
              path: 'notifications',
              summary: _notices(ref),
            ),
            _PageTile(Icons.group_outlined, 'Foyer', path: 'foyer', summary: _household(ref)),
            _PageTile(
              Icons.inventory_2_outlined,
              'Mes données',
              path: 'donnees',
              summary: lastBackup == null
                  ? 'Les sauvegarder, les exporter'
                  : 'Dernière sauvegarde le ${fullDate(lastBackup)}',
            ),
            _PageTile(
              Icons.manage_accounts_outlined,
              'Compte',
              path: 'compte',
              summary: ref.watch(accountRepositoryProvider).hasPassword
                  ? 'Mot de passe, déconnexion'
                  : 'Déconnexion, suppression',
            ),
          ],
        ),
        const ProfileSectionTitle('Apparence'),
        TileCard(
          tiles: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Align(
                alignment: Alignment.centerLeft,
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
            if (ref.watch(canAddWidgetProvider).value ?? false)
              ListTile(
                leading: const Icon(Icons.widgets_outlined),
                title: const Text("Rappels sur l'écran d'accueil"),
                subtitle: const Text("Touche ici pour l'ajouter : ce qui est à faire, sans ouvrir Pawfolio"),
                onTap: () => ref.read(remindersWidgetProvider).add(),
              ),
          ],
        ),
        const ProfileSectionTitle('Aide'),
        TileCard(
          tiles: [
            ListTile(
              leading: const Icon(Icons.feedback_outlined),
              title: const Text('Signaler un problème'),
              subtitle: const Text('Une panne, un oubli, une idée'),
              onTap: () => _tellProblem(context),
            ),
            if (versions.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.auto_awesome_outlined),
                title: const Text('Quoi de neuf ?'),
                subtitle: const Text('Ce que les mises à jour ont apporté'),
                onTap: () => showWhatsNew(context, versions),
              ),
            ListTile(
              leading: const Icon(Icons.description_outlined),
              title: const Text('Licences des logiciels utilisés'),
              trailing: const LineEnd.page(),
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
    );
  }

  /// When vaccinations are announced, or why nothing is. Null as long as it isn't known.
  static String? _notices(WidgetRef ref) {
    if (ref.watch(noticesAllowedProvider).value == false) {
      return "Bloquées dans les réglages d'Android";
    }
    if (ref.watch(browserProvider) != null) {
      switch (ref.watch(pushProvider).value) {
        case null:
          return null;
        case PushState.off:
          return 'À activer sur cet appareil';
        case PushState.blocked:
          return 'Bloquées sur cet appareil';
        case PushState.unavailable:
          return ref.watch(calendarFeedProvider).value == null
              ? 'Pas sur cet appareil'
              : 'Dans ton calendrier';
        case PushState.on:
      }
    }
    final notices = ref.watch(noticesProvider).value ?? const NoticeChoices();
    bool isSilent(NoticeKind kind) => notices[kind].dayBefore == null && notices[kind].sameDay == null;
    if (!isSilent(NoticeKind.care)) return notices[NoticeKind.care].label.replaceAll('\nLe', ', le');
    return isSilent(NoticeKind.appointment) ? 'Aucune' : 'Seulement pour les rendez-vous';
  }

  /// Who else is in there.
  static String? _household(WidgetRef ref) {
    final people = ref.watch(householdProvider).value;
    if (people == null) return null;
    final userId = ref.watch(currentUserIdProvider).value;
    final others = [
      for (final person in people)
        if (person.userId != userId) person,
    ];
    return switch (others) {
      [] => 'Suivre tes animaux à plusieurs',
      [final other] => 'Avec ${other.firstName ?? 'une autre personne'}',
      _ => 'Avec ${others.length} autres personnes',
    };
  }
}

/// Leads to one of [profileScreens].
class _PageTile extends StatelessWidget {
  const _PageTile(this.icon, this.title, {required this.path, required this.summary});

  final IconData icon;
  final String title;
  final String path;
  final String? summary;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon),
    title: Text(title),
    subtitle: summary == null ? null : Text(summary!),
    trailing: const LineEnd.page(),
    onTap: () => context.push('/profile/$path'),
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
        onTap: () => showFormSheet(context, FirstNameForm(firstName: firstName)),
      ),
    );
  }
}
