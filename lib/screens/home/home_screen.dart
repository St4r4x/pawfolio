import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app_updates.dart';
import '../../data/tips.dart';
import '../../formatting.dart';
import '../../insights.dart';
import '../../models/moment.dart';
import '../../models/pet.dart';
import '../../providers/app_version_provider.dart';
import '../../providers/calendar_feed_provider.dart';
import '../../providers/clock_provider.dart';
import '../../providers/first_name_provider.dart';
import '../../providers/link_opener_provider.dart';
import '../../providers/moments_provider.dart';
import '../../providers/pet_records_provider.dart';
import '../../providers/pets_provider.dart';
import '../../providers/push_provider.dart';
import '../../providers/reminders_provider.dart';
import '../../reminders.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/calendar_tile.dart';
import '../../widgets/emergency_button.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/foods_tile.dart';
import '../../widgets/home_screen_hint.dart';
import '../../widgets/large_text.dart';
import '../../widgets/load_error.dart';
import '../../widgets/peek.dart';
import '../../widgets/pet_avatar.dart';
import '../../widgets/push_tile.dart';
import '../../widgets/quick_action.dart';
import '../../widgets/record_icons.dart';
import '../../widgets/record_tile.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/status_pill.dart';
import '../../widgets/whats_new.dart';
import '../moments/moment_actions.dart';
import '../pet_detail/widgets/export_sheet.dart';
import '../records/add_sheet.dart';
import '../records/weight_form.dart';
import '../reminders/widgets/reminder_tile.dart';
import 'widgets/moments_card.dart';
import 'widgets/pet_form.dart';
import 'widgets/visit_follow_up.dart';

const _sidePadding = EdgeInsets.symmetric(horizontal: 20);

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  /// How old [pet] turns today, on its birthday only.
  static int? _age(WidgetRef ref, Pet pet) => pet.birthDate == null || pet.birthDateApproximate
      ? null
      : birthdayToday(pet.birthDate!, now: ref.watch(clockProvider)());

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pets = ref.watch(petsProvider);
    void refresh() {
      ref.invalidate(petsProvider);
      ref.invalidate(upcomingRemindersProvider);
      ref.invalidate(momentsProvider);
      ref.invalidate(appUpdateProvider);
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () async => refresh(),
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 20),
            children: [
              const Padding(padding: _sidePadding, child: _Greeting()),
              const SizedBox(height: 14),
              if (ref.watch(appUpdateProvider).value case final update?)
                Padding(
                  padding: _sidePadding + const EdgeInsets.only(bottom: 14),
                  child: _NewVersion(update),
                )
              else
                WhatsNewCard(margin: _sidePadding + const EdgeInsets.only(bottom: 14)),
              HomeScreenHint(margin: _sidePadding + const EdgeInsets.only(bottom: 14)),
              if (ref.watch(calendarOfferProvider).value ?? false)
                Padding(
                  padding: _sidePadding + const EdgeInsets.only(bottom: 14),
                  child: Card(
                    child: ref.watch(pushProvider).value == PushState.unavailable
                        ? CalendarTile(onClose: ref.read(calendarOfferProvider.notifier).close)
                        : PushTile(onClose: ref.read(calendarOfferProvider.notifier).close),
                  ),
                ),
              ...pets.when(
                loading: () => [
                  Padding(padding: _sidePadding, child: Skeleton.list()),
                ],
                error: (error, _) => [LoadError(error: error, onRetry: refresh)],
                data: (all) {
                  final pets = [
                    for (final pet in all)
                      if (!pet.isInMemory) pet,
                  ];
                  final inMemory = [
                    for (final pet in all)
                      if (pet.isInMemory) pet,
                  ];
                  return [
                    if (all.isEmpty) const _NoPets(),
                    if (pets.isNotEmpty) ...[
                      for (final pet in pets)
                        if (_age(ref, pet) case final age?)
                          Padding(
                            padding: _sidePadding + const EdgeInsets.only(bottom: 14),
                            child: _Birthday(pet, age),
                          ),
                      VisitFollowUp(margin: _sidePadding + const EdgeInsets.only(bottom: 14)),
                      const Padding(padding: _sidePadding, child: _ToDo()),
                      const SizedBox(height: 14),
                      MomentsCard(pets, margin: _sidePadding + const EdgeInsets.only(bottom: 14)),
                      _Pets(pets),
                      const SizedBox(height: 20),
                      Padding(padding: _sidePadding, child: _TipOfTheDay(pets)),
                      const SizedBox(height: 14),
                      const Padding(padding: _sidePadding, child: FoodsTile()),
                    ],
                    if (inMemory.isNotEmpty)
                      Padding(
                        padding: _sidePadding + EdgeInsets.only(top: pets.isEmpty ? 0 : 24),
                        child: _InMemory(inMemory, alone: pets.isEmpty),
                      ),
                  ];
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Greeting extends ConsumerWidget {
  const _Greeting();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final firstName = ref.watch(firstNameProvider).value;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  firstName == null ? 'Bonjour' : 'Bonjour $firstName',
                  style: theme.textTheme.headlineMedium,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                capitalized(weekdayDate(ref.watch(clockProvider)())),
                style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
        const EmergencyButton(),
      ],
    );
  }
}

/// A newer version of the app, installed in one tap. Android asks for confirmation.
class _NewVersion extends ConsumerWidget {
  const _NewVersion(this.update);

  final AppUpdate update;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (:percent, :failed) = ref.watch(updateDownloadProvider);
    // This card may be gone by the time someone is done reading about it.
    final downloads = ref.read(updateDownloadProvider.notifier);
    void install() => downloads.start(update.download);
    const leading = Icon(Icons.system_update_outlined);

    if (percent != null) {
      return Card(
        child: ListTile(
          leading: leading,
          title: Text('Téléchargement : $percent %'),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              const Text('Android te demandera ensuite de confirmer.'),
              ExcludeSemantics(child: LinearProgressIndicator(value: percent / 100)),
            ],
          ),
        ),
      );
    }
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            leading: leading,
            title: const Text('Nouvelle version disponible'),
            subtitle: Text(
              failed
                  ? "L'installation n'a pas abouti. Vérifie ta connexion, puis réessaie."
                  : "Touche ici pour l'installer. Tes données ne bougent pas.",
            ),
            trailing: Icon(
              failed ? Icons.refresh : Icons.download,
              size: 20,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            onTap: install,
          ),
          if (failed || update.about.news.isNotEmpty)
            Padding(
              // Lined up with the text above.
              padding: const EdgeInsets.fromLTRB(44, 0, 16, 8),
              child: TextButton(
                onPressed: failed
                    ? () => _openInBrowser(context, ref)
                    : () async {
                        final wanted = await showWhatsNew(
                          context,
                          [update.about],
                          action: 'Installer',
                        );
                        if (wanted) install();
                      },
                child: Text(failed ? 'Télécharger avec le navigateur' : 'Voir ce qui change'),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _openInBrowser(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(linkOpenerProvider)(update.download);
    } catch (error) {
      debugPrint('$error');
      messenger.showSnackBar(
        const SnackBar(content: Text("Impossible d'ouvrir le téléchargement.")),
      );
    }
  }
}

/// A pet's birthday, the day it comes.
class _Birthday extends StatelessWidget {
  const _Birthday(this.pet, this.age);

  final Pet pet;
  final int age;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      color: colors.primaryContainer,
      elevation: 0,
      child: ListTile(
        leading: PetAvatar(species: pet.species, radius: 22, photoUrl: pet.photoUrl),
        title: Text('Joyeux anniversaire, ${pet.name} !'),
        subtitle: Text(age == 1 ? "1 an aujourd'hui" : "$age ans aujourd'hui"),
        trailing: Icon(Icons.cake_outlined, color: colors.onPrimaryContainer),
        onTap: () => context.push('/pets/${pet.id}'),
      ),
    );
  }
}

/// A section's title, with its action at the end of the line.
class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title, {required this.action});

  final String title;
  final Widget action;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Semantics(
          header: true,
          child: Text(title, style: Theme.of(context).textTheme.titleLarge),
        ),
      ),
      action,
    ],
  );
}

/// How many reminders the home screen shows, before the pets.
const _shown = 3;

/// What is late or due within a week, the most pressing first.
class _ToDo extends ConsumerWidget {
  const _ToDo();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionTitle(
          'À faire',
          action: TextButton(
            onPressed: () => context.go('/reminders'),
            child: const Text('Tout voir'),
          ),
        ),
        const SizedBox(height: 4),
        ref
            .watch(upcomingRemindersProvider)
            .when(
              loading: Skeleton.list,
              error: (error, _) => LoadError(
                error: error,
                onRetry: () => ref.invalidate(upcomingRemindersProvider),
              ),
              data: (reminders) {
                bool isToday(DueItem item) =>
                    item.isAppointment && item.urgency == ReminderUrgency.today;
                final pressing = [
                  // It won't wait, whatever is late.
                  ...reminders.where(isToday),
                  ...reminders.where(
                    (item) => item.urgency != ReminderUrgency.later && !isToday(item),
                  ),
                ];
                return TileCard(
                  tiles: pressing.isEmpty
                      ? [_NothingToDo(next: reminders.firstOrNull)]
                      : [
                          for (final item in pressing.take(_shown))
                            ReminderTile(item, actions: ReminderTileActions.done),
                          if (pressing.length > _shown) _MoreToDo(pressing.length - _shown),
                        ],
                );
              },
            ),
      ],
    );
  }
}

/// How many reminders are as pressing as those above, but left out.
class _MoreToDo extends StatelessWidget {
  const _MoreToDo(this.count);

  final int count;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
    title: Text(count == 1 ? 'Et 1 autre rappel' : 'Et $count autres rappels'),
    trailing: Icon(
      Icons.chevron_right,
      size: 20,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    ),
    onTap: () => context.go('/reminders'),
  );
}

class _NothingToDo extends StatelessWidget {
  const _NothingToDo({required this.next});

  final DueItem? next;

  @override
  Widget build(BuildContext context) {
    final next = this.next;
    return ListTile(
      contentPadding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      leading: const Icon(Icons.check_circle_outline, size: 28),
      title: const Text('Rien à faire cette semaine'),
      subtitle: Text(
        next == null
            ? 'Les rappels de vaccins, de traitements et de rendez-vous arriveront ici.'
            : 'Prochain rappel : ${next.label} (${next.petName}), le ${withTime(shortDate(next.dueDate), next.time)}.',
      ),
    );
  }
}

class _TipOfTheDay extends ConsumerWidget {
  const _TipOfTheDay(this.pets);

  final List<Pet> pets;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final now = ref.watch(clockProvider)();
    final tip = tipOfTheDay(now, tipSubjects(pets, now: now));
    return Card(
      // Set apart from what there is to do: this can wait.
      color: theme.colorScheme.primaryContainer,
      elevation: 0,
      child: ListTile(
        leading: Icon(tip.icon, color: theme.colorScheme.onPrimaryContainer),
        title: Text(tip.title),
        subtitle: Text('Conseil du jour · ${tip.theme.label}'),
        trailing: Icon(Icons.chevron_right, size: 20, color: theme.colorScheme.onSurfaceVariant),
        onTap: () => context.push('/conseils'),
      ),
    );
  }
}

class _Pets extends ConsumerWidget {
  const _Pets(this.pets);

  final List<Pet> pets;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reminders = ref.watch(upcomingRemindersProvider).value ?? const <DueItem>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: _sidePadding,
          child: _SectionTitle(
            'Mes animaux',
            action: TextButton.icon(
              onPressed: () => showFormSheet(context, const PetForm()),
              icon: const Icon(Icons.add, size: 20),
              label: const Text('Ajouter', semanticsLabel: 'Ajouter un animal'),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Padding(
          padding: _sidePadding,
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Two side by side on a phone, more once it is held sideways. Alone, a pet
              // gets the whole width.
              final columns = usesLargeText(context)
                  ? 1
                  : max(2, constraints.maxWidth ~/ 210).clamp(1, pets.length);
              return Column(
                spacing: 12,
                children: [
                  for (var start = 0; start < pets.length; start += columns)
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 12,
                        children: [
                          for (var i = start; i < start + columns; i++)
                            Expanded(
                              child: i < pets.length ? _card(pets[i], reminders) : const SizedBox(),
                            ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  _PetCard _card(Pet pet, List<DueItem> reminders) => _PetCard(
    pet: pet,
    status: petStatus([
      for (final item in reminders)
        if (item.petId == pet.id) item,
    ]),
  );
}

/// What holding [pet] down shows.
Peek _petPeek(BuildContext context, Pet pet) {
  final container = ProviderScope.containerOf(context, listen: false);
  final now = container.read(clockProvider)();
  return Peek(
    title: pet.name,
    insights: readPetRecords(
      container,
      pet.id,
    ).then((records) => petInsights(pet, records, now: now)),
    actions: [
      if (!pet.isInMemory) ...[
        QuickAction(
          Icons.monitor_weight_outlined,
          'Peser',
          () => showFormSheet(context, WeightForm(petId: pet.id)),
        ),
        QuickAction(
          momentIcon(MomentKind.meal),
          'Noter un repas',
          () => noteMoment(context, pet, MomentKind.meal),
        ),
        QuickAction(Icons.add, 'Ajouter au carnet', () => showAddSheet(context, [pet])),
      ],
      QuickAction(Icons.ios_share, 'Partager le carnet', () => showExportSheet(context, pet)),
      QuickAction(
        Icons.edit_outlined,
        'Modifier la fiche',
        () => showFormSheet(context, PetForm(existing: pet)),
      ),
    ],
  );
}

class _PetCard extends ConsumerWidget {
  const _PetCard({required this.pet, required this.status});

  final Pet pet;
  final ({ReminderUrgency urgency, String label})? status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    return Peekable(
      options: 'Options de ${pet.name}',
      peek: () => _petPeek(context, pet),
      child: Card(
        child: InkWell(
          onTap: () => context.push('/pets/${pet.id}'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 150,
                child: HeroMode(
                  // Opened from another tab, a pet's page has no visible card for
                  // its portrait to fly from.
                  enabled: TickerMode.valuesOf(context).enabled,
                  child: PetPortrait(pet: pet),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(pet.name, style: text.titleLarge),
                    // One per line: side by side, they rarely fit in half a screen.
                    for (final line in breedAndAge(pet, now: ref.watch(clockProvider)()))
                      Text(line, style: text.bodySmall),
                    if (status case (:final urgency, :final label)) ...[
                      const SizedBox(height: 10),
                      StatusPill(urgency: urgency, label: label),
                    ],
                  ],
                ),
              ),
              // At the bottom of every card, however much the others have to say.
              const Spacer(),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
                child: TextButton.icon(
                  onPressed: () => showFormSheet(context, WeightForm(petId: pet.id)),
                  icon: const Icon(Icons.monitor_weight_outlined, size: 20),
                  label: Text('Peser', semanticsLabel: 'Peser ${pet.name}'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The pets that died, below everything there is to do for the others.
class _InMemory extends StatelessWidget {
  const _InMemory(this.pets, {required this.alone});

  final List<Pet> pets;

  /// Whether there is no other pet: this is then the only place to add one from.
  final bool alone;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Semantics(
        header: true,
        child: Text('En souvenir', style: Theme.of(context).textTheme.titleLarge),
      ),
      const SizedBox(height: 12),
      TileCard(
        tiles: [
          for (final pet in pets)
            Peekable(
              key: ValueKey(pet.id),
              peek: () => _petPeek(context, pet),
              child: ListTile(
                leading: PetAvatar(species: pet.species, radius: 22, photoUrl: pet.photoUrl),
                title: Text(pet.name),
                subtitle: Text(yearsLabel(pet)),
                trailing: Icon(
                  Icons.chevron_right,
                  size: 20,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                onTap: () => context.push('/pets/${pet.id}'),
              ),
            ),
        ],
      ),
      if (alone) ...[
        const SizedBox(height: 12),
        TextButton.icon(
          onPressed: () => showFormSheet(context, const PetForm()),
          icon: const Icon(Icons.add, size: 20),
          label: const Text('Ajouter un animal'),
        ),
      ],
    ],
  );
}

class _NoPets extends StatelessWidget {
  const _NoPets();

  @override
  Widget build(BuildContext context) => EmptyState(
    illustration: const LineIllustration('no_pets'),
    title: 'Aucun animal pour le moment',
    subtitle: 'Ajoute ton premier animal pour suivre sa santé.',
    action: FilledButton.icon(
      onPressed: () => showFormSheet(context, const PetForm()),
      icon: const Icon(Icons.add, size: 22),
      label: const Text('Ajouter un animal'),
    ),
  );
}
