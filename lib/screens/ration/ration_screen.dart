import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../body_shape.dart';
import '../../error_message.dart';
import '../../feeding.dart';
import '../../formatting.dart';
import '../../models/pet.dart';
import '../../models/ration.dart';
import '../../models/weight_entry.dart';
import '../../providers/clock_provider.dart';
import '../../providers/pet_records_provider.dart';
import '../../providers/pets_provider.dart';
import '../../providers/rations_provider.dart';
import '../../weights.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/load_error.dart';
import '../../widgets/pet_avatar.dart';
import '../../widgets/record_tile.dart';
import '../home/widgets/pet_form.dart';
import '../records/target_weight_form.dart';
import '../records/weight_form.dart';
import 'bag_card.dart';
import 'ration_form.dart';

/// How much a dog or a cat should eat, from what it weighs, how old it is, and what is in
/// its bowl.
class RationScreen extends ConsumerWidget {
  const RationScreen({required this.petId, super.key});

  final String petId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pet = ref.watch(petsProvider).value?.where((pet) => pet.id == petId).firstOrNull;
    return Scaffold(
      // Typing happens in sheets above this page: it has no reason to move.
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        title: const Text('Ration'),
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
      body: pet == null
          ? const Center(child: CircularProgressIndicator())
          : ref
                .watch(petRecordsProvider(petId))
                .when(
                  skipLoadingOnReload: true,
                  loading: () => const Center(child: CircularProgressIndicator()),
                  error: (error, _) => LoadError(
                    error: error,
                    onRetry: () => refreshPetRecords(ref, petId),
                  ),
                  data: (records) => _body(context, ref, pet, records),
                ),
    );
  }

  Widget _body(BuildContext context, WidgetRef ref, Pet pet, PetRecords records) {
    final now = ref.watch(clockProvider)();
    const illustration = Icon(Icons.restaurant_outlined, size: 64);
    if (!isWeaned(pet, now: now)) {
      return EmptyState(
        illustration: illustration,
        title: 'Encore trop jeune',
        subtitle:
            'Avant deux mois, ${pet.name} a besoin de lait et change vite : demande à ton véto '
            'quoi lui donner, et combien.',
      );
    }
    final weight = records.weights.firstOrNull;
    if (weight == null) {
      return EmptyState(
        illustration: illustration,
        title: 'Combien pèse ${pet.name} ?',
        subtitle: 'Sa ration dépend de son poids, puis de son âge.',
        action: FilledButton(
          onPressed: () => showFormSheet(context, WeightForm(petId: petId)),
          child: Text('Peser ${pet.name}'),
        ),
      );
    }
    final ration = records.ration;
    final daily = ration == null
        ? null
        : DailyRation.of(pet, ration, weight.weightKg, now: now);
    if (ration == null || daily == null) {
      return EmptyState(
        illustration: illustration,
        title: 'Combien donner à ${pet.name} ?',
        subtitle:
            'Dis ce que ${pet.name} mange : Pawfolio calcule la quantité par jour et par repas, '
            'selon son poids et son âge.',
        action: FilledButton(
          onPressed: () => showFormSheet(context, RationForm(pet: pet)),
          child: const Text('Calculer sa ration'),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        _Bowl(pet, ration, daily, weight),
        const SizedBox(height: 12),
        _Advice(pet, ration, daily, weight),
        if (daily.dry > 0)
          Padding(padding: const EdgeInsets.only(bottom: 12), child: BagCard(pet)),
        _Adjustment(pet, ration),
        const SizedBox(height: 20),
        const Text(
          "C'est un point de départ : à poids égal, deux animaux n'ont pas les mêmes besoins. "
          'Compare avec le tableau du sac. En cas de maladie, de régime, de gestation ou '
          "d'allaitement, suis la ration donnée par ton véto.",
        ),
        const SizedBox(height: 20),
        Text(
          "Calcul fait en $feedingCheckedOn d'après : $feedingSources.",
          style: Theme.of(context).textTheme.bodySmall,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

/// How much, and what it was worked out from.
class _Bowl extends ConsumerWidget {
  const _Bowl(this.pet, this.ration, this.daily, this.weight);

  final Pet pet;
  final Ration ration;
  final DailyRation daily;
  final WeightEntry weight;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final text = Theme.of(context).textTheme;
    final young = isYoung(pet.birthDate, now: now);
    final from = [
      WeightUnit.kilograms.label(fedWeight(pet, weight.weightKg, now: now)),
      if (pet.birthDate case final birthDate?)
        ageLabel(birthDate, now: now, approximate: pet.birthDateApproximate),
      if (!young && pet.neutered != null) neuteredLabel(pet)!,
      if (ration.activity case final activity? when !young)
        'activité ${uncapitalized(activity.label)}',
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(ration.foodName ?? 'Par jour', style: text.bodySmall),
            const SizedBox(height: 2),
            Text(daily.amountLabel, style: text.headlineMedium),
            Text(
              '${ration.foodName == null ? '' : 'par jour, '}${daily.mealsLabel}',
              style: text.titleMedium,
            ),
            const SizedBox(height: 12),
            Text('${daily.kcalLabel} par jour, pour ${from.join(', ')}.'),
            const SizedBox(height: 6),
            Text(
              'Des friandises ? Au plus ${daily.treatsLabel} par jour, à retirer de la gamelle.',
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 16,
              children: [
                TextButton.icon(
                  style: TextButton.styleFrom(padding: const EdgeInsets.only(right: 12)),
                  onPressed: () =>
                      showFormSheet(context, RationForm(pet: pet, existing: ration)),
                  icon: const Icon(Icons.edit_outlined, size: 20),
                  label: const Text('Modifier'),
                ),
                TextButton.icon(
                  style: TextButton.styleFrom(padding: const EdgeInsets.only(right: 12)),
                  onPressed: () => showFormSheet(context, WeightForm(petId: pet.id)),
                  icon: const Icon(Icons.monitor_weight_outlined, size: 20),
                  label: const Text('Peser'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// What would make the calculation better, or stands in its way.
class _Advice extends ConsumerWidget {
  const _Advice(this.pet, this.ration, this.daily, this.weight);

  final Pet pet;
  final Ration ration;
  final DailyRation daily;
  final WeightEntry weight;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final young = isYoung(pet.birthDate, now: now);
    const kg = WeightUnit.kilograms;
    final fed = fedWeight(pet, weight.weightKg, now: now);
    void weigh() => showFormSheet(context, WeightForm(petId: pet.id));
    void target() => showFormSheet(context, TargetWeightForm(petId: pet.id, unit: kg));
    void describe() => showFormSheet(context, PetForm(existing: pet));
    final tiles = [
      if (daily.dry == 0 && ration.food == PetFood.both)
        const _Note(
          Icons.info_outline,
          'Sa pâtée suffit pour la journée : pas besoin de croquettes en plus.',
        ),
      if (isWeighingOld(weight.recordedAt, pet, now: now))
        _Note(
          Icons.monitor_weight_outlined,
          'Dernière pesée le ${shortDate(weight.recordedAt)} : pèse ${pet.name} de nouveau, la '
          'ration suivra.',
          action: ('Peser', weigh),
        )
      else if (young)
        _Note(
          Icons.trending_up,
          'En pleine croissance, sa ration change vite : pèse ${pet.name} toutes les deux '
          'semaines.',
          action: ('Peser', weigh),
        ),
      if (fed < weight.weightKg)
        _Note(
          Icons.flag_outlined,
          '${pet.name} pèse ${kg.label(weight.weightKg)} : la ration est calculée pour '
          '${kg.label(fed)}, le haut de son poids cible. Un vrai régime se décide avec ton véto.',
        )
      else if (fed > weight.weightKg)
        _Note(
          Icons.flag_outlined,
          '${pet.name} pèse ${kg.label(weight.weightKg)} : la ration est calculée pour '
          '${kg.label(fed)}, le bas de son poids cible. Une perte de poids qui dure se montre au '
          'véto.',
        ),
      // Next to a target, the scales say it better.
      if (pet.bodyCheck case final check? when pet.targetWeight == null)
        if (check.shape == BodyShape.thin)
          _Note(
            Icons.flag_outlined,
            'Trop maigre le ${shortDate(check.on)} : montre ${pet.name} à ton véto avant '
            "d'augmenter beaucoup sa ration. Une maigreur peut cacher autre chose.",
          )
        else if (check.shape == BodyShape.round)
          _Note(
            Icons.flag_outlined,
            'Trop rond le ${shortDate(check.on)} : cette ration est celle de son poids '
            "d'aujourd'hui. Demande à ton véto combien ${pet.name} devrait peser, et note-le : "
            'la ration suivra.',
            action: ('Noter son poids cible', target),
          ),
      if (daily.isAverage)
        _Note(
          Icons.receipt_long_outlined,
          "Calculée avec des calories moyennes. D'une marque à l'autre, la ration change d'un "
          'quart : note celles de l\'emballage.',
          action: (
            'Noter les calories',
            () => showFormSheet(context, RationForm(pet: pet, existing: ration)),
          ),
        ),
      if (pet.birthDate == null)
        _Note(
          Icons.cake_outlined,
          'Sans son âge, la ration est celle d\'un adulte. Ajoute-le à sa fiche.',
          action: ('Compléter sa fiche', describe),
        ),
      if (!young && pet.neutered == null)
        _Note(
          Icons.pets,
          "Stérilisation inconnue : la ration est calculée comme si c'était fait. Précise-le "
          'dans sa fiche.',
          action: ('Compléter sa fiche', describe),
        ),
    ];
    return tiles.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: TileCard(tiles: tiles),
          );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.icon, this.text, {this.action});

  final IconData icon;
  final String text;

  /// What there is to do about it.
  final (String, VoidCallback)? action;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: colors.surfaceContainerHighest,
        foregroundColor: colors.onSurface,
        child: Icon(icon, size: 22),
      ),
      title: Text(text, style: Theme.of(context).textTheme.bodyMedium),
      subtitle: switch (action) {
        (final label, final onPressed) => Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            style: TextButton.styleFrom(padding: const EdgeInsets.only(right: 12)),
            onPressed: onPressed,
            child: Text(label),
          ),
        ),
        null => null,
      },
    );
  }
}

/// What the scales say after a while is right, whatever the calculation.
class _Adjustment extends ConsumerStatefulWidget {
  const _Adjustment(this.pet, this.ration);

  final Pet pet;
  final Ration ration;

  @override
  ConsumerState<_Adjustment> createState() => _AdjustmentState();
}

class _AdjustmentState extends ConsumerState<_Adjustment> {
  static const _step = 5;

  /// Beyond that, something else is wrong.
  static const _limit = 30;

  bool _saving = false;

  Future<void> _change(int by) async {
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() => _saving = true);
    try {
      await container
          .read(rationsRepositoryProvider)
          .save(widget.ration.adjustedTo(widget.ration.adjustment + by));
      container.invalidate(rationProvider(widget.pet.id));
      await container.read(rationProvider(widget.pet.id).future);
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(error))));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final adjustment = widget.ration.adjustment;
    final text = Theme.of(context).textTheme;
    final young = isYoung(widget.pet.birthDate, now: ref.watch(clockProvider)());
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            Text('À ajuster', style: text.titleMedium),
            Text(
              young
                  ? 'Ses côtes se sentent sous la main sans se voir : la ration est bonne. Elles '
                        'disparaissent ou se voient ? Change-la un peu.'
                  : 'Pèse ${widget.pet.name} dans un mois. Son poids monte ? Donne un peu moins. '
                        'Il descend ? Un peu plus.',
            ),
            if (adjustment != 0)
              Text(
                '${adjustment > 0 ? '+' : '−'}${adjustment.abs()}\u00a0% par rapport au calcul',
                style: text.labelLarge,
              ),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                spacing: 12,
                children: [
                  for (final (label, icon, by) in [
                    ('Moins', Icons.remove, -_step),
                    ('Plus', Icons.add, _step),
                  ])
                    Expanded(
                      child: FilledButton.tonalIcon(
                        onPressed: _saving || (adjustment + by).abs() > _limit
                            ? null
                            : () => _change(by),
                        icon: Icon(icon, size: 20),
                        label: Text(label),
                      ),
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
