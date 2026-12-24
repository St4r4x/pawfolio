import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../data/breeds.dart';
import '../../../error_message.dart';
import '../../../models/pet.dart';
import '../../../providers/pet_photo_uploader_provider.dart';
import '../../../providers/pets_provider.dart';
import '../../../widgets/app_form_sheet.dart';
import '../../../widgets/choice_chips.dart';
import '../../../widgets/confirm_dialog.dart';
import '../../../widgets/date_field.dart';
import '../../../widgets/inline_error.dart';
import '../../../widgets/labeled_field.dart';
import '../../../widgets/pet_avatar.dart';
import '../../../widgets/species_picker.dart';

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
  late final _allergies = TextEditingController(text: widget.existing?.allergies);
  final _breedFocus = FocusNode();
  late String _species = widget.existing?.species ?? 'dog';
  late DateTime? _birthDate = widget.existing?.birthDate;
  late String? _sex = widget.existing?.sex;
  late bool? _neutered = widget.existing?.neutered;
  late String? _photoUrl = widget.existing?.photoUrl;
  bool _uploadingPhoto = false;

  /// What went wrong with the photo or the deletion. Saving has its own
  /// message, handled by [AppFormSheet].
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _breed.dispose();
    _microchip.dispose();
    _allergies.dispose();
    _breedFocus.dispose();
    super.dispose();
  }

  Future<void> _changePhoto() async {
    final choice = await _showPhotoSourceSheet(context, hasPhoto: _photoUrl != null);
    if (choice == null || !mounted) return;
    if (choice == _PhotoChoice.remove) {
      setState(() => _photoUrl = null);
      return;
    }
    setState(() {
      _uploadingPhoto = true;
      _error = null;
    });
    try {
      final url = await ref.read(petPhotoUploaderProvider)(
        choice == _PhotoChoice.camera ? ImageSource.camera : ImageSource.gallery,
      );
      if (url != null && mounted) setState(() => _photoUrl = url);
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _uploadingPhoto = false);
    }
  }

  String get _microchipDigits => _microchip.text.replaceAll(RegExp(r'[\s.-]'), '');

  String? _validate() {
    if (_name.text.trim().isEmpty) return 'Indique le nom de ton animal.';
    // Fifteen digits everywhere in Europe, nine or ten on some older chips.
    if (!RegExp(r'^(|\d{9}|\d{10}|\d{15})$').hasMatch(_microchipDigits)) {
      return 'Vérifie le numéro de puce : il compte 15 chiffres.';
    }
    return null;
  }

  Future<void> _save(ProviderContainer container) async {
    final existing = widget.existing;
    final breed = _breed.text.trim();
    final allergies = _allergies.text.trim();
    final pet = Pet(
      id: existing?.id ?? '',
      ownerId: existing?.ownerId ?? '',
      name: _name.text.trim(),
      species: _species,
      breed: breed.isEmpty ? null : breed,
      birthDate: _birthDate,
      photoUrl: _photoUrl,
      sex: _sex,
      neutered: _neutered,
      microchip: _microchipDigits.isEmpty ? null : _microchipDigits,
      allergies: allergies.isEmpty ? null : allergies,
    );
    final repository = container.read(petsRepositoryProvider);
    await (existing == null ? repository.create(pet) : repository.update(pet));
    container.invalidate(petsProvider);
  }

  Future<void> _delete(Pet pet) async {
    final confirmed = await confirmDeletion(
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

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    return AppFormSheet(
      title: existing == null ? 'Nouvel animal' : 'Modifier ${existing.name}',
      validate: _validate,
      onSave: _save,
      footer: existing == null
          ? null
          : TextButton(
              onPressed: () => _delete(existing),
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
              ),
              child: Text('Supprimer ${existing.name}', textAlign: TextAlign.center),
            ),
      fields: [
        Column(
          children: [
            PetAvatar(species: _species, radius: 44, photoUrl: _photoUrl),
            TextButton.icon(
              onPressed: _uploadingPhoto ? null : _changePhoto,
              icon: _uploadingPhoto
                  ? const SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.camera_alt_outlined, size: 18),
              label: Text(_photoUrl == null ? 'Ajouter une photo' : 'Changer la photo'),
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
        LabeledField(
          label: 'Race (facultatif)',
          child: Autocomplete<String>(
            textEditingController: _breed,
            focusNode: _breedFocus,
            optionsBuilder: (value) {
              final query = value.text.toLowerCase();
              return breedsForSpecies(
                _species,
              ).where((breed) => breed.toLowerCase().contains(query));
            },
            fieldViewBuilder: (context, controller, focusNode, _) => TextField(
              controller: controller,
              focusNode: focusNode,
              textCapitalization: TextCapitalization.words,
            ),
          ),
        ),
        DateField(
          label: 'Date de naissance (facultatif)',
          date: _birthDate,
          lastDate: DateTime.now(),
          onChanged: (date) => setState(() => _birthDate = date),
        ),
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
          label: 'Allergies (facultatif)',
          child: TextField(
            controller: _allergies,
            minLines: 1,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(hintText: 'Aliment, médicament, pollen…'),
          ),
        ),
      ],
    );
  }
}

enum _PhotoChoice { camera, gallery, remove }

Future<_PhotoChoice?> _showPhotoSourceSheet(BuildContext context, {required bool hasPhoto}) =>
    showModalBottomSheet<_PhotoChoice>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (choice, icon, label) in [
              (_PhotoChoice.camera, Icons.camera_alt_outlined, 'Prendre une photo'),
              (_PhotoChoice.gallery, Icons.photo_library_outlined, 'Choisir dans la galerie'),
              if (hasPhoto) (_PhotoChoice.remove, Icons.pets, 'Revenir au dessin'),
            ])
              ListTile(
                leading: Icon(icon),
                title: Text(label),
                onTap: () => Navigator.of(sheetContext).pop(choice),
              ),
          ],
        ),
      ),
    );
