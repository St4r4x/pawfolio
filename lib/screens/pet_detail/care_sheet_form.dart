import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../care_sheet.dart';
import '../../feeding.dart';
import '../../formatting.dart';
import '../../models/favorite_vet.dart';
import '../../models/pet.dart';
import '../../providers/care_sheet_sender_provider.dart';
import '../../providers/clock_provider.dart';
import '../../providers/favorite_vets_provider.dart';
import '../../providers/pets_provider.dart';
import '../../providers/rations_provider.dart';
import '../../providers/reminders_provider.dart';
import '../../providers/treatments_provider.dart';
import '../../providers/weight_entries_provider.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/choice_chips.dart';
import '../../widgets/date_field.dart';
import '../../widgets/labeled_field.dart';
import '../../widgets/notes_field.dart';

/// Prepares the page to send to whoever keeps the pet. What the app knows goes
/// in by itself; the rest is written once and kept for the next time.
class CareSheetForm extends ConsumerStatefulWidget {
  const CareSheetForm({required this.pet, super.key});

  final Pet pet;

  @override
  ConsumerState<CareSheetForm> createState() => _CareSheetFormState();
}

class _CareSheetFormState extends ConsumerState<CareSheetForm> {
  late final _meals = TextEditingController(text: widget.pet.care.meals ?? _ration());
  late final _habits = TextEditingController(text: widget.pet.care.habits);

  /// What it eats, when that is known already. Its page, below this form, has loaded both.
  String? _ration() {
    final pet = widget.pet;
    final ration = ref.read(rationProvider(pet.id)).value;
    final weight = ref.read(weightEntriesProvider(pet.id)).value?.firstOrNull;
    if (ration == null || weight == null) return null;
    return switch (DailyRation.of(
      pet,
      ration,
      weight.weightKg,
      now: ref.read(clockProvider)(),
    )) {
      final daily? => capitalized(feedingLabel(ration, daily)),
      null => null,
    };
  }

  /// Most people give the same number for all their pets.
  late final _contact = TextEditingController(
    text:
        widget.pet.care.contact ??
        ref.read(petsProvider).value?.map((pet) => pet.care.contact).nonNulls.firstOrNull,
  );
  DateTime? _from;
  DateTime? _until;

  /// The favorite vet tapped, once one has been. Null inside means none of them.
  ({String? id})? _chosenVet;

  /// The main one unless told otherwise: it comes first.
  FavoriteVet? _vetAmong(List<FavoriteVet> vets) => switch (_chosenVet) {
    (:final id) => vets.where((vet) => vet.id == id).firstOrNull,
    null => vets.firstOrNull,
  };

  @override
  void dispose() {
    _meals.dispose();
    _habits.dispose();
    _contact.dispose();
    super.dispose();
  }

  String? _problem() => switch ((_from, _until)) {
    (final from?, final until?) when daysUntil(until, now: from) < 0 =>
      'Le retour est avant le départ.',
    _ => null,
  };

  Future<void> _send(ProviderContainer container) async {
    final care = (
      meals: notesOrNull(_meals),
      habits: notesOrNull(_habits),
      contact: notesOrNull(_contact),
    );
    final vets = onePerClinic(container.read(favoriteVetsProvider).value ?? const []);
    final vet = _vetAmong(vets);
    if (care != widget.pet.care) {
      await container.read(petsRepositoryProvider).setCare(widget.pet.id, care);
      container.invalidate(petsProvider);
    }
    final reminders = await container.read(upcomingRemindersProvider.future);
    final treatments = await container.read(treatmentsProvider(widget.pet.id).future);
    await container.read(careSheetSenderProvider)(
      CareSheet(
        pet: widget.pet.withCare(care),
        from: _from,
        until: _until,
        tasks: careTasks(
          reminders: reminders.where((item) => item.petId == widget.pet.id),
          treatments: treatments,
          now: container.read(clockProvider)(),
          from: _from,
          until: _until,
        ),
        vet: vet?.clinic,
      ),
    );
  }

  Widget _writtenField(String label, TextEditingController controller, String hint) =>
      LabeledField(
        label: label,
        child: TextField(
          controller: controller,
          minLines: 2,
          maxLines: 6,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(hintText: hint),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final vets = onePerClinic(ref.watch(favoriteVetsProvider).value ?? const []);
    final vet = _vetAmong(vets);
    return AppFormSheet(
      title: 'Fiche de garde',
      petId: widget.pet.id,
      action: 'Envoyer la fiche',
      validate: _problem,
      onSave: _send,
      fields: [
        Text(
          'Une page à envoyer à la personne qui garde ${widget.pet.name}. Ses allergies, ses '
          'maladies et ses traitements prévus y sont déjà.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        _writtenField('Repas', _meals, "Deux fois par jour, 150 g, croquettes sous l'évier"),
        _writtenField(
          'Habitudes et consignes',
          _habits,
          'Promenades, peurs, où est la laisse…',
        ),
        _writtenField(
          'À joindre en cas de besoin',
          _contact,
          "Ton numéro, et celui d'un proche",
        ),
        if (vets.isNotEmpty)
          LabeledField(
            label: 'Vétérinaire',
            child: ChoiceChips(
              options: {for (final vet in vets) vet.id: vet.clinic.name},
              value: vet?.id,
              onChanged: (id) => setState(() => _chosenVet = (id: id == vet?.id ? null : id)),
            ),
          ),
        DateField(
          label: 'Départ',
          isOptional: true,
          date: _from,
          onChanged: (date) => setState(() => _from = date),
        ),
        DateField(
          label: 'Retour',
          isOptional: true,
          date: _until,
          onChanged: (date) => setState(() => _until = date),
        ),
      ],
    );
  }
}
