import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../first_year.dart';
import '../../formatting.dart';
import '../../models/pet.dart';
import '../../providers/clock_provider.dart';
import '../../providers/pet_records_provider.dart';
import '../../providers/pets_provider.dart';
import '../../reminders.dart';
import '../../theme.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/load_error.dart';
import '../../widgets/pet_avatar.dart';
import '../../widgets/record_tile.dart';
import '../../widgets/section_title.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/status_pill.dart';
import '../home/widgets/pet_form.dart';
import '../records/treatment_form.dart';
import '../records/vaccination_form.dart';
import '../records/vet_visit_form.dart';

/// What a puppy or a kitten needs in its first year: now, later, and what is done already.
class FirstYearScreen extends ConsumerWidget {
  const FirstYearScreen({required this.petId, super.key});

  final String petId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pets = ref.watch(petsProvider);
    final pet = pets.value?.where((pet) => pet.id == petId).firstOrNull;
    final now = ref.watch(clockProvider)();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sa première année'),
        actions: [
          if (pet != null)
            Padding(
              padding: const EdgeInsets.only(right: 20),
              child: Semantics(
                label: pet.name,
                child: PetAvatar(species: pet.species, radius: 18, photoUrl: pet.photoUrl),
              ),
            ),
        ],
      ),
      body: switch (pet) {
        // Opened from its address, in a browser.
        null when pets.hasValue => const EmptyState(
          illustration: LineIllustration('no_pets'),
          title: "Cet animal n'existe plus",
        ),
        null => const SkeletonPage(),
        final pet when !isInFirstYear(pet, now: now) => EmptyState(
          illustration: const LineIllustration('no_pets'),
          title: 'Rien à montrer ici',
          subtitle: pet.birthDate == null
              ? 'Ajoute la date de naissance de ${pet.name}, ou son âge, dans sa fiche.'
              : "Cette page suit les chiots et les chatons jusqu'à un an.",
        ),
        final pet => RefreshIndicator(
          onRefresh: () async => refreshPetRecords(ref, petId),
          child: ref
              .watch(petRecordsProvider(petId))
              .when(
                skipLoadingOnReload: true,
                loading: () => const SkeletonPage(),
                error: (error, _) => LoadError(
                  error: error,
                  onRetry: () => refreshPetRecords(ref, petId),
                ),
                data: (records) => _Steps(pet: pet, records: records, now: now),
              ),
        ),
      },
    );
  }
}

class _Steps extends StatelessWidget {
  const _Steps({required this.pet, required this.records, required this.now});

  final Pet pet;
  final PetRecords records;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final steps = firstYearOf(
      pet,
      vaccinations: records.vaccinations,
      treatments: records.treatments,
      vetVisits: records.vetVisits,
      now: now,
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      children: [
        _AgeCard(pet: pet, now: now),
        for (final (title, group) in [
          ('En ce moment', steps.where((step) => step.isPressing)),
          ('Plus tard', steps.where((step) => step.status == MilestoneStatus.later)),
          ('Déjà fait', steps.where((step) => step.status == MilestoneStatus.done)),
        ])
          if (group.isNotEmpty) ...[
            SectionTitle(title),
            TileCard(
              tiles: [
                for (final step in group)
                  _MilestoneTile(step, actions: _actionsOf(context, step)),
              ],
            ),
          ],
        const SizedBox(height: 24),
        Text(
          "Des repères, pas une ordonnance : ton véto connaît ${pet.name}, et c'est lui qui "
          'décide. Sources : $firstYearSources. Vérifié en $firstYearCheckedOn.',
          style: Theme.of(context).textTheme.bodySmall,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  /// What can be noted about [step], while there is something to do.
  Map<String, Widget> _actionsOf(BuildContext context, Milestone step) {
    // The next dose settles the reminder of the one before.
    final lastShot = coreShots(pet, records.vaccinations).lastOrNull;
    final lastDewormer = dewormers(records.treatments).lastOrNull;
    return !step.isPressing
        ? const {}
        : switch (step.kind) {
            MilestoneKind.firstShot ||
            MilestoneKind.nextShots ||
            MilestoneKind.sixMonthShot => {
              'Noter une dose': VaccinationForm(petId: pet.id, renews: lastShot),
            },
            MilestoneKind.dewormer => {
              'Noter un vermifuge': TreatmentForm(petId: pet.id, renews: lastDewormer),
            },
            MilestoneKind.identity => {'Noter son numéro': PetForm(existing: pet)},
            MilestoneKind.neutering => {
              'Noter un rendez-vous': VetVisitForm(petId: pet.id, reason: 'Stérilisation'),
              "C'est fait": PetForm(existing: pet),
            },
            MilestoneKind.yearVisit => {
              'Noter un rendez-vous': VetVisitForm(petId: pet.id, reason: "Visite d'un an"),
            },
            MilestoneKind.socialising || MilestoneKind.teeth => const {},
          };
  }
}

/// How old it is, and how far along its first year.
class _AgeCard extends StatelessWidget {
  const _AgeCard({required this.pet, required this.now});

  final Pet pet;
  final DateTime now;

  static const _months = 12;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final lived = ageInMonths(pet.birthDate!, now: now);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Semantics(
              header: true,
              child: Text(
                '${pet.name} a ${youngAgeLabel(pet, now: now)}',
                style: theme.textTheme.titleLarge,
              ),
            ),
            // Said just above.
            ExcludeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 6,
                children: [
                  Row(
                    spacing: 4,
                    children: [
                      for (var month = 0; month < _months; month++)
                        Expanded(
                          child: Container(
                            height: 8,
                            decoration: BoxDecoration(
                              // The month under way counts.
                              color: month <= lived
                                  ? colors.primary
                                  : colors.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                    ],
                  ),
                  // On two lines rather than cut, when text is large.
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: 12,
                    children: [
                      for (final label in const ['Naissance', '6 mois', '1 an'])
                        Text(label, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

IconData _iconOf(MilestoneKind kind) => switch (kind) {
  MilestoneKind.firstShot ||
  MilestoneKind.nextShots ||
  MilestoneKind.sixMonthShot => Icons.vaccines_outlined,
  MilestoneKind.dewormer => Icons.medication_outlined,
  MilestoneKind.identity => Icons.badge_outlined,
  MilestoneKind.socialising => Icons.emoji_people_outlined,
  MilestoneKind.teeth => Icons.sentiment_satisfied_alt_outlined,
  MilestoneKind.neutering => Icons.healing_outlined,
  MilestoneKind.yearVisit => Icons.medical_services_outlined,
};

class _MilestoneTile extends StatelessWidget {
  const _MilestoneTile(this.step, {required this.actions});

  final Milestone step;

  /// What each button says, and the form it opens.
  final Map<String, Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tone = StatusColors.of(context).onTrack;
    final Milestone(:kind, :status, :details) = step;
    final done = status == MilestoneStatus.done;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 14, 16, actions.isEmpty ? 14 : 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          CircleAvatar(
            backgroundColor: done ? tone.soft : colors.surfaceContainerHighest,
            foregroundColor: done ? tone.strong : colors.onSurface,
            child: Icon(done ? Icons.check : _iconOf(kind), size: 20),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MergeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 4,
                    children: [
                      Text(kind.title, style: theme.textTheme.titleMedium),
                      if (status == MilestoneStatus.toCheck)
                        const StatusPill(urgency: ReminderUrgency.soon, label: 'À vérifier'),
                      Text(
                        step.when,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colors.onSurface,
                          fontWeight: done ? null : FontWeight.w600,
                        ),
                      ),
                      if (details != null)
                        // Narrow as it is, the column would start lines with a colon.
                        Text(
                          details.replaceAllMapped(RegExp(' ([:?])'), (it) => '\u00a0${it[1]}'),
                          style: theme.textTheme.bodyMedium,
                        ),
                    ],
                  ),
                ),
                if (actions.isNotEmpty)
                  Wrap(
                    spacing: 16,
                    children: [
                      for (final MapEntry(key: label, value: form) in actions.entries)
                        TextButton(
                          // Lined up with the text above.
                          style: TextButton.styleFrom(padding: EdgeInsets.zero),
                          onPressed: () => showFormSheet(context, form),
                          child: Text(label),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
