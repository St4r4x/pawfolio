import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../error_message.dart';
import '../../../models/pet.dart';
import '../../../providers/current_user_id_provider.dart';
import '../../../providers/pets_provider.dart';
import '../../../widgets/app_form_sheet.dart';
import '../../../widgets/birth_field.dart';
import '../../../widgets/breed_field.dart';
import '../../../widgets/choice_chips.dart';
import '../../../widgets/confirm_dialog.dart';
import '../../../widgets/inline_error.dart';
import '../../../widgets/labeled_field.dart';
import '../../../widgets/pet_photo_field.dart';
import '../../../widgets/species_picker.dart';
import 'memory_form.dart';

class PetForm extends ConsumerStatefulWidget {
  const PetForm({this.existing, super.key});

  final Pet? existing;

  @override
  ConsumerState<PetForm> createState() => _PetFormState();
}

class _PetFormState extends ConsumerState<PetForm> {
  late final _name = TextEditingController(text: widget.existing?.name);
  late final _breed = TextEditingController(text: widget.existing?.breed);
  late final _microchip = TextEditingController(
    text: switch (widget.existing?.microchip) {
      final microchip? => microchipLabel(microchip),
      null => null,
    },
  );
  late final _tattoo = TextEditingController(text: widget.existing?.tattoo);
  late final _allergies = TextEditingController(text: widget.existing?.allergies);
  late final _conditions = TextEditingController(text: widget.existing?.conditions);
  late String _species = widget.existing?.species ?? 'dog';
  late Birth? _birth = switch (widget.existing) {
    Pet(birthDate: final date?, :final birthDateApproximate) => (
      date: date,
      approximate: birthDateApproximate,
    ),
    _ => null,
  };
  late String? _sex = widget.existing?.sex;
  late bool? _neutered = widget.existing?.neutered;
  late String? _photoUrl = widget.existing?.photoUrl;

  late final _hasDetails = switch (widget.existing) {
    Pet(
      :final sex,
      :final neutered,
      :final microchip,
      :final tattoo,
      :final allergies,
      :final conditions,
    ) =>
      (sex ?? neutered ?? microchip ?? tattoo ?? allergies ?? conditions) != null,
    null => false,
  };

  /// What went wrong with the deletion. Saving has its own message, handled by
  /// [AppFormSheet].
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _breed.dispose();
    _microchip.dispose();
    _tattoo.dispose();
    _allergies.dispose();
    _conditions.dispose();
    super.dispose();
  }

  String get _microchipDigits => _microchip.text.replaceAll(RegExp(r'[\s.-]'), '');

  String get _tattooed => _tattoo.text.replaceAll(RegExp(r'[\s.-]'), '').toUpperCase();

  String? _validate() {
    if (_name.text.trim().isEmpty) return 'Indique le nom de ton animal.';
    // Fifteen digits everywhere in Europe, nine or ten on some older chips.
    if (!RegExp(r'^(|\d{9}|\d{10}|\d{15})$').hasMatch(_microchipDigits)) {
      return 'Vérifie le numéro de puce : il compte 15 chiffres.';
    }
    // Three letters and three digits in France, often with a digit before them. Other
    // countries have their own.
    if (!RegExp(r'^(|[A-Z0-9]{3,12})$').hasMatch(_tattooed)) {
      return 'Vérifie le tatouage : des lettres et des chiffres, comme 2ABC123.';
    }
    return null;
  }

  Future<void> _save(ProviderContainer container) async {
    final existing = widget.existing;
    final breed = _breed.text.trim();
    final allergies = _allergies.text.trim();
    final conditions = _conditions.text.trim();
    final pet = Pet(
      id: existing?.id ?? '',
      ownerId: existing?.ownerId ?? '',
      name: _name.text.trim(),
      species: _species,
      breed: breed.isEmpty ? null : breed,
      birthDate: _birth?.date,
      birthDateApproximate: _birth?.approximate ?? false,
      photoUrl: _photoUrl,
      sex: _sex,
      neutered: _neutered,
      microchip: _microchipDigits.isEmpty ? null : _microchipDigits,
      tattoo: _tattooed.isEmpty ? null : _tattooed,
      allergies: allergies.isEmpty ? null : allergies,
      conditions: conditions.isEmpty ? null : conditions,
    );
    final repository = container.read(petsRepositoryProvider);
    await (existing == null ? repository.create(pet) : repository.update(pet));
    container.invalidate(petsProvider);
  }

  Future<void> _delete(Pet pet) async {
    final confirmed = await confirm(
      context,
      title: 'Supprimer ${pet.name} ?',
      message:
          'Ses vaccins, pesées, traitements, rendez-vous et documents seront aussi '
          'supprimés. Cette action est définitive.',
    );
    if (!confirmed) return;
    try {
      await ref.read(petsRepositoryProvider).delete(pet);
      ref.invalidate(petsProvider);
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    }
  }

  /// Once done, there is nothing left to change here.
  Future<void> _keepInMemory(Pet pet) async {
    final kept = await showFormSheet(context, MemoryForm(pet: pet));
    if (kept && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    final userId = ref.watch(currentUserIdProvider).value;
    final isSomeoneElses = userId != null && existing != null && existing.ownerId != userId;
    return AppFormSheet(
      title: existing == null ? 'Nouvel animal' : 'Modifier ${existing.name}',
      validate: _validate,
      onSave: _save,
      footer: existing == null
          ? null
          : Column(
              children: [
                // First: most people would rather keep it than delete it.
                if (!existing.isInMemory)
                  TextButton(
                    onPressed: () => _keepInMemory(existing),
                    child: const Text('Garder en souvenir', textAlign: TextAlign.center),
                  ),
                if (isSomeoneElses)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      'Seule la personne qui a ajouté ${existing.name} peut supprimer sa fiche.',
                      style: Theme.of(context).textTheme.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                  )
                else
                  TextButton(
                    onPressed: () => _delete(existing),
                    style: TextButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.error,
                    ),
                    child: Text('Supprimer ${existing.name}', textAlign: TextAlign.center),
                  ),
              ],
            ),
      fields: [
        Column(
          children: [
            PetPhotoField(
              species: _species,
              photoUrl: _photoUrl,
              ownerId: existing?.ownerId,
              onChanged: (url) => setState(() => _photoUrl = url),
            ),
            if (_error != null) InlineError(_error!),
          ],
        ),
        LabeledField(
          label: 'Nom',
          child: TextField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
          ),
        ),
        SpeciesPicker(
          value: _species,
          onChanged: (species) => setState(() => _species = species),
        ),
        BreedField(controller: _breed, species: _species),
        BirthField(birth: _birth, onChanged: (birth) => setState(() => _birth = birth)),
        // What few people know by heart, or fill in on the first day.
        ExpansionTile(
          title: const Text('Plus de détails'),
          subtitle: Text(
            'Sexe, stérilisation, puce, tatouage, allergies, maladies',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
          initiallyExpanded: _hasDetails,
          // Typed text stays when it is folded again.
          maintainState: true,
          shape: const Border(),
          tilePadding: EdgeInsets.zero,
          childrenPadding: const EdgeInsets.only(top: 8),
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 18,
              children: [
                // Neither is always known, so tapping an answer again takes it back.
                LabeledField(
                  label: 'Sexe (facultatif)',
                  child: ChoiceChips<String?>(
                    options: const {'male': 'Mâle', 'female': 'Femelle'},
                    value: _sex,
                    onChanged: (sex) => setState(() => _sex = sex == _sex ? null : sex),
                  ),
                ),
                LabeledField(
                  label: 'Stérilisation (facultatif)',
                  child: ChoiceChips<bool?>(
                    options: {
                      true: _sex == 'female' ? 'Stérilisée' : 'Stérilisé',
                      false: _sex == 'female' ? 'Non stérilisée' : 'Non stérilisé',
                    },
                    value: _neutered,
                    onChanged: (neutered) =>
                        setState(() => _neutered = neutered == _neutered ? null : neutered),
                  ),
                ),
                LabeledField(
                  label: 'Numéro de puce (facultatif)',
                  child: TextField(
                    controller: _microchip,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(hintText: '15 chiffres'),
                  ),
                ),
                LabeledField(
                  label: 'Numéro de tatouage (facultatif)',
                  child: TextField(
                    controller: _tattoo,
                    textCapitalization: TextCapitalization.characters,
                    autocorrect: false,
                    decoration: const InputDecoration(hintText: '2ABC123'),
                  ),
                ),
                LabeledField(
                  label: 'Allergies (facultatif)',
                  child: TextField(
                    controller: _allergies,
                    minLines: 1,
                    maxLines: 3,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(hintText: 'Aliment, médicament, pollen…'),
                  ),
                ),
                LabeledField(
                  label: 'Maladies chroniques (facultatif)',
                  child: TextField(
                    controller: _conditions,
                    minLines: 1,
                    maxLines: 3,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(hintText: 'Diabète, épilepsie, arthrose…'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}
