import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../feeding.dart';
import '../../models/pet.dart';
import '../../models/ration.dart';
import '../../providers/clock_provider.dart';
import '../../providers/rations_provider.dart';
import '../../weights.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/choice_chips.dart';
import '../../widgets/date_field.dart';
import '../../widgets/deletion.dart';
import '../../widgets/labeled_field.dart';
import '../../widgets/more_details.dart';

/// What a pet eats, how rich it is, and how much the pet moves.
class RationForm extends ConsumerStatefulWidget {
  const RationForm({required this.pet, this.existing, super.key});

  final Pet pet;
  final Ration? existing;

  @override
  ConsumerState<RationForm> createState() => _RationFormState();
}

class _RationFormState extends ConsumerState<RationForm> {
  late final _now = ref.read(clockProvider)();
  late final _isYoung = isYoung(widget.pet.birthDate, now: _now);

  late PetFood _food = widget.existing?.food ?? PetFood.dry;
  late PetActivity? _activity = widget.existing?.activity;
  late int _meals = widget.existing?.meals ?? usualMeals(widget.pet, now: _now);
  late final _name = TextEditingController(text: widget.existing?.foodName);
  late final _dryKcal = _numberOf(widget.existing?.dryKcal);
  late final _wetKcal = _numberOf(widget.existing?.wetKcal);
  late final _wetGrams = _numberOf(widget.existing?.wetGrams);

  static TextEditingController _numberOf(int? value) =>
      TextEditingController(text: value == null ? null : '$value');

  bool get _hasDry => _food != PetFood.wet;
  bool get _hasWet => _food != PetFood.dry;

  int? get _grams => switch (int.tryParse(_wetGrams.text.trim())) {
    final grams? when grams >= 5 && grams <= 3000 => grams,
    _ => null,
  };

  @override
  void dispose() {
    for (final controller in [_name, _dryKcal, _wetKcal, _wetGrams]) {
      controller.dispose();
    }
    super.dispose();
  }

  String? _problem() {
    bool isWrong(TextEditingController controller, ({int min, int max}) range) =>
        controller.text.trim().isNotEmpty && parseKcal(controller.text, range) == null;
    if (_hasWet && isWrong(_wetKcal, wetKcalRange)) {
      return 'Vérifie les calories de la pâtée, par exemple $averageWetKcal pour 100 g.';
    }
    if (_food == PetFood.both && _grams == null) {
      return 'Indique combien de pâtée par jour, par exemple 85 g.';
    }
    if (_hasDry && isWrong(_dryKcal, dryKcalRange)) {
      return 'Vérifie les calories des croquettes, par exemple $averageDryKcal pour 100 g.';
    }
    return !_isYoung && _activity == null ? 'Choisis son activité.' : null;
  }

  Future<void> _save(ProviderContainer container) async {
    final name = _name.text.trim();
    await container
        .read(rationsRepositoryProvider)
        .save(
          Ration(
            petId: widget.pet.id,
            food: _food,
            meals: _meals,
            foodName: name.isEmpty ? null : name,
            dryKcal: _hasDry ? parseKcal(_dryKcal.text, dryKcalRange) : null,
            wetKcal: _hasWet ? parseKcal(_wetKcal.text, wetKcalRange) : null,
            wetGrams: _food == PetFood.both ? _grams : null,
            activity: _activity,
            adjustment: widget.existing?.adjustment ?? 0,
          ),
        );
    container.invalidate(rationProvider(widget.pet.id));
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    return AppFormSheet(
      title: 'Sa nourriture',
      petId: widget.pet.id,
      action: 'Calculer sa ration',
      validate: _problem,
      onSave: _save,
      deletion: existing == null
          ? null
          : Deletion(
              label: 'Supprimer sa ration',
              done: 'Ration supprimée',
              delete: (container) =>
                  container.read(rationsRepositoryProvider).delete(existing.petId),
              restore: (container) => container.read(rationsRepositoryProvider).save(existing),
              refreshes: [rationProvider(existing.petId)],
            ),
      fields: [
        LabeledField(
          label: 'Croquettes ou pâtée',
          child: ChoiceChips(
            options: {for (final food in PetFood.values) food: food.label},
            value: _food,
            onChanged: (food) => setState(() => _food = food),
          ),
        ),
        if (_food == PetFood.both)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LabeledField(
                label: 'Pâtée par jour',
                child: TextField(
                  controller: _wetGrams,
                  decoration: const InputDecoration(
                    suffixText: 'g',
                    // Otherwise the unit only shows once something is typed.
                    floatingLabelBehavior: FloatingLabelBehavior.always,
                  ),
                  keyboardType: TextInputType.number,
                ),
              ),
              const NoticeLine(
                'Les croquettes complètent le reste de la journée',
                icon: Icons.restaurant_outlined,
              ),
            ],
          ),
        // It grows whatever it does.
        if (!_isYoung)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LabeledField(
                label: 'Son activité',
                child: ChoiceChips(
                  options: {for (final it in PetActivity.values) it: it.label},
                  value: _activity,
                  onChanged: (activity) => setState(() => _activity = activity),
                ),
              ),
              if (_activity case final activity?)
                NoticeLine(activity.describe(widget.pet.species), icon: Icons.pets),
            ],
          ),
        LabeledField(
          label: 'Repas par jour',
          child: ChoiceChips(
            options: {for (var meals = 1; meals <= 5; meals++) meals: '$meals'},
            value: _meals,
            onChanged: (meals) => setState(() => _meals = meals),
          ),
        ),
        MoreDetails(
          summary: 'marque, calories',
          isOpen: existing != null,
          children: [
            LabeledField(
              label: 'Marque',
              isOptional: true,
              child: TextField(
                controller: _name,
                textCapitalization: TextCapitalization.sentences,
              ),
            ),
            if (_hasWet)
              _KcalField(
                key: const ValueKey(PetFood.wet),
                label: 'Calories de la pâtée',
                controller: _wetKcal,
                average: averageWetKcal,
              ),
            if (_hasDry)
              _KcalField(
                key: const ValueKey(PetFood.dry),
                label: 'Calories des croquettes',
                controller: _dryKcal,
                average: averageDryKcal,
              ),
          ],
        ),
      ],
    );
  }
}

/// How rich the food is. Not every bag says so: the label, which is the same everywhere, is
/// then enough to work it out.
class _KcalField extends StatefulWidget {
  const _KcalField({
    required this.label,
    required this.controller,
    required this.average,
    super.key,
  });

  final String label;
  final TextEditingController controller;
  final int average;

  @override
  State<_KcalField> createState() => _KcalFieldState();
}

class _KcalFieldState extends State<_KcalField> {
  bool _fromLabel = false;
  final _parts = {
    for (final name in ['Protéines', 'Matières grasses', 'Fibres', 'Cendres', 'Humidité'])
      name: TextEditingController(),
  };

  @override
  void dispose() {
    for (final part in _parts.values) {
      part.dispose();
    }
    super.dispose();
  }

  /// Fills in the field above once everything is typed, and empties it as long as it isn't:
  /// a number from half a label would be wrong.
  void _workOut() {
    final parts = [
      for (final part in _parts.values) double.tryParse(part.text.trim().replaceAll(',', '.')),
    ];
    final kcal = switch (parts) {
      [final protein?, final fat?, final fibre?, final ash?, final water?] => kcalFromLabel(
        protein: protein,
        fat: fat,
        fibre: fibre,
        ash: ash,
        water: water,
      ),
      _ => null,
    };
    widget.controller.text = kcal == null ? '' : '$kcal';
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      LabeledField(
        label: widget.label,
        isOptional: true,
        child: TextField(
          controller: widget.controller,
          decoration: InputDecoration(
            hintText: '${widget.average} en moyenne',
            suffixText: 'kcal / 100 g',
            // Otherwise the unit only shows once something is typed.
            floatingLabelBehavior: FloatingLabelBehavior.always,
          ),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
        ),
      ),
      if (!_fromLabel)
        TextButton(
          style: TextButton.styleFrom(padding: const EdgeInsets.only(right: 12)),
          onPressed: () => setState(() => _fromLabel = true),
          child: const Text("Pas écrit sur l'emballage ?"),
        )
      else ...[
        const SizedBox(height: 10),
        const Text(
          'Recopie ses « constituants analytiques », en %. Sans humidité indiquée sur des '
          'croquettes, mets 10.',
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) => Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final MapEntry(key: name, value: part) in _parts.entries)
                SizedBox(
                  width: (constraints.maxWidth - 12) / 2,
                  child: LabeledField(
                    label: name,
                    child: TextField(
                      controller: part,
                      onChanged: (_) => _workOut(),
                      decoration: const InputDecoration(
                        suffixText: '%',
                        floatingLabelBehavior: FloatingLabelBehavior.always,
                      ),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    ],
  );
}
