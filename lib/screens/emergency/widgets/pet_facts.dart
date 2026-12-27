import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../doses.dart';
import '../../../formatting.dart';
import '../../../models/journal_entry.dart';
import '../../../models/pet.dart';
import '../../../models/treatment.dart';
import '../../../providers/clock_provider.dart';
import '../../../providers/journal_provider.dart';
import '../../../providers/treatments_provider.dart';
import '../../../providers/weight_entries_provider.dart';
import '../../../weights.dart';
import '../../../widgets/fact_grid.dart';

/// What whoever answers will ask about the pet, ready to be read out.
class PetFacts extends ConsumerWidget {
  const PetFacts(this.pet, {super.key});

  final Pet pet;

  /// How long a treatment given once may still matter.
  static const _recentDays = 30;

  /// How long a symptom is worth telling right away.
  static const _symptomDays = 7;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final weight = ref.watch(weightEntriesProvider(pet.id)).value?.firstOrNull;
    final treatments = [
      for (final treatment in ref.watch(treatmentsProvider(pet.id)).value ?? const <Treatment>[])
        if (treatment.isUnderWay(now: now) || _isRecent(treatment, now)) treatment,
    ];
    final symptoms = [
      for (final entry in ref.watch(journalProvider(pet.id)).value ?? const <JournalEntry>[])
        if (-daysUntil(entry.date, now: now) < _symptomDays) entry,
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: FactGrid([
          Fact(pet.name, _description(pet, now)),
          Fact('Poids', switch (weight) {
            null => 'Pas encore pesé',
            final entry =>
              '${WeightUnit.of(pet.species).label(entry.weightKg)}, '
                  'le ${shortDate(entry.recordedAt)}',
          }),
          Fact('Allergies', pet.allergies ?? 'Aucune notée'),
          Fact('Maladies chroniques', pet.conditions ?? 'Aucune notée'),
          Fact(
            'Traitements récents',
            treatments.isEmpty
                ? 'Aucun noté'
                : [
                    for (final treatment in treatments)
                      '${withAmount(treatment.name, treatment.amount)}, '
                          '${treatment.isUnderWay(now: now) ? 'en cours' : 'le ${shortDate(treatment.dateGiven)}'}',
                  ].join('\n'),
          ),
          if (symptoms.isNotEmpty)
            Fact(
              'Dans son journal',
              [
                for (final entry in symptoms)
                  [
                    entry.symptom.label,
                    pastDayLabel(entry.date, time: entry.time, now: now),
                    if (entry.symptom == Symptom.other) ?entry.notes,
                  ].join(', '),
              ].join('\n'),
            ),
        ]),
      ),
    );
  }

  static bool _isRecent(Treatment treatment, DateTime now) {
    final days = -daysUntil(treatment.lastDay ?? treatment.dateGiven, now: now);
    return days >= 0 && days <= _recentDays;
  }

  /// "Chien, Berger Allemand, 5 ans, mâle, stérilisé"
  static String _description(Pet pet, DateTime now) => [
    speciesLabel(pet.species),
    ?pet.breed,
    if (pet.birthDate case final birthDate?)
      ageLabel(birthDate, now: now, approximate: pet.birthDateApproximate),
    if (sexLabel(pet) case final sex?) sex.toLowerCase(),
  ].join(', ');
}
