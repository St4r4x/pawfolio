import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../browser.dart';
import '../../care_sheet.dart';
import '../../error_message.dart';
import '../../feeding.dart';
import '../../formatting.dart';
import '../../models/favorite_vet.dart';
import '../../models/pet.dart';
import '../../models/sitting.dart';
import '../../providers/care_sheet_sender_provider.dart';
import '../../providers/clock_provider.dart';
import '../../providers/favorite_vets_provider.dart';
import '../../providers/pets_provider.dart';
import '../../providers/rations_provider.dart';
import '../../providers/reminders_provider.dart';
import '../../providers/sittings_provider.dart';
import '../../providers/text_sharer_provider.dart';
import '../../providers/treatments_provider.dart';
import '../../providers/weight_entries_provider.dart';
import '../../sittings.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/choice_chips.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/date_field.dart';
import '../../widgets/inline_error.dart';
import '../../widgets/labeled_field.dart';
import '../../widgets/line_end.dart';
import '../../widgets/notes_field.dart';
import '../../widgets/quick_action.dart';

/// Prepares what whoever looks after the pet needs: a link, where they also tick what is
/// done, or a page to print. What the app knows goes in by itself; the rest is written once
/// and kept for the next time.
class CareSheetForm extends ConsumerStatefulWidget {
  const CareSheetForm({required this.pet, this.sitting, super.key});

  final Pet pet;

  /// The stay whose link was sent already, if there is one.
  final Sitting? sitting;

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

  bool _byLink = true;
  late final _sitter = TextEditingController(text: widget.sitting?.sitter);
  late DateTime? _from = widget.sitting?.from;
  late DateTime? _until = widget.sitting?.until;

  /// The other pets that the same person looks after.
  late final _others = {
    for (final id in widget.sitting?.petIds ?? const <String>[])
      if (id != widget.pet.id) id,
  };

  /// Kept once it is there: should sending its link fail, trying again must not make another.
  late Sitting? _sitting = widget.sitting;

  /// The favorite vet tapped, once one has been. Null inside means none of them.
  late ({String? id})? _chosenVet = switch (widget.sitting) {
    null => null,
    final sitting => (id: sitting.vetId),
  };

  /// The main one unless told otherwise: it comes first.
  FavoriteVet? _vetAmong(List<FavoriteVet> vets) => switch (_chosenVet) {
    (:final id) => vets.where((vet) => vet.id == id).firstOrNull,
    null => vets.firstOrNull,
  };

  /// One per clinic, and the one chosen before rather than its double.
  List<FavoriteVet> _vets(List<FavoriteVet>? all) =>
      onePerClinic(all ?? const [], keep: widget.sitting?.vetId);

  @override
  void dispose() {
    _meals.dispose();
    _habits.dispose();
    _contact.dispose();
    _sitter.dispose();
    super.dispose();
  }

  String? _problem() {
    final (from, until) = (_from, _until);
    if (_byLink) {
      if (_sitter.text.trim().isEmpty) return 'Écris qui garde ${widget.pet.name}.';
      if (from == null) return 'Choisis le jour du départ.';
      if (until == null) return 'Choisis le jour du retour : le lien cesse de marcher après.';
    }
    if (from == null || until == null) return null;
    final days = daysUntil(until, now: from);
    if (days < 0) return 'Le retour est avant le départ.';
    if (!_byLink) return null;
    if (daysUntil(until, now: ref.read(clockProvider)()) < 0) return 'Le retour est déjà passé.';
    if (days > longestSitting) {
      return 'Un lien marche $longestSitting jours au plus. Pour plus longtemps, invite la '
          'personne dans ton foyer.';
    }
    return null;
  }

  Future<void> _save(ProviderContainer container) async {
    final care = (
      meals: notesOrNull(_meals),
      habits: notesOrNull(_habits),
      contact: notesOrNull(_contact),
    );
    final vet = _vetAmong(_vets(container.read(favoriteVetsProvider).value));
    if (care != widget.pet.care) {
      await container.read(petsRepositoryProvider).setCare(widget.pet.id, care);
      container.invalidate(petsProvider);
    }
    await (_byLink ? _saveSitting(container, vet) : _sendPage(container, care, vet));
  }

  Future<void> _saveSitting(ProviderContainer container, FavoriteVet? vet) async {
    final plan = (
      sitter: _sitter.text.trim(),
      from: _from!,
      until: _until!,
      petIds: [widget.pet.id, ..._others],
      vetId: vet?.id,
    );
    final sittings = container.read(sittingsRepositoryProvider);
    if (_sitting case final existing?) {
      await sittings.update(existing.id, plan);
    } else {
      _sitting = await sittings.create(plan);
    }
    container.invalidate(sittingsProvider);
    // Whoever got a link already has it.
    if (widget.sitting == null) await _sendLink(container, _sitting!);
  }

  Future<void> _sendLink(ProviderContainer container, Sitting sitting) async {
    final pets = container.read(petsProvider).value ?? const <Pet>[];
    await container.read(textSharerProvider)(
      sitterMessage(
        sitting,
        [
          for (final id in sitting.petIds)
            ?pets.where((pet) => pet.id == id).firstOrNull?.name,
        ],
        sitterLink(sitting, browser: container.read(browserProvider)),
      ),
    );
  }

  Future<void> _stop(Sitting sitting) async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final sure = await confirm(
      context,
      title: "Arrêter l'accès de ${sitting.sitter} ?",
      message: 'Son lien ne marchera plus, tout de suite. Ce qui a été coché reste dans le carnet.',
      action: 'Arrêter',
    );
    if (!sure) return;
    try {
      await container.read(sittingsRepositoryProvider).stop(sitting.id);
      container.invalidate(sittingsProvider);
      navigator.pop();
      messenger.showSnackBar(
        SnackBar(content: Text('Le lien de ${sitting.sitter} ne marche plus.')),
      );
    } catch (error) {
      if (mounted) setState(() => _failure = errorMessage(error));
    }
  }

  /// Why the access could not be stopped.
  String? _failure;

  Future<void> _sendPage(ProviderContainer container, PetCare care, FavoriteVet? vet) async {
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
    final name = widget.pet.name;
    final sitting = widget.sitting;
    final vets = _vets(ref.watch(favoriteVetsProvider).value);
    final vet = _vetAmong(vets);
    final others = [
      for (final pet in ref.watch(petsProvider).value ?? const <Pet>[])
        if (pet.id != widget.pet.id && !pet.isInMemory) pet,
    ];
    final small = Theme.of(context).textTheme.bodySmall;
    return AppFormSheet(
      title: 'Faire garder',
      petId: widget.pet.id,
      action: switch ((_byLink, sitting)) {
        (false, _) => 'Envoyer la fiche',
        (true, null) => 'Envoyer le lien',
        (true, _) => 'Enregistrer',
      },
      validate: _problem,
      onSave: _save,
      actions: [
        if (sitting != null)
          QuickAction(
            Icons.link_off,
            "Arrêter l'accès",
            () => _stop(sitting),
            destructive: true,
          ),
      ],
      fields: [
        if (_failure case final failure?) InlineError(failure),
        if (sitting != null)
          _LinkCard(
            sitting,
            onSend: () => _sendLink(ProviderScope.containerOf(context, listen: false), sitting),
          ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            ChoiceChips(
              options: const {true: 'Un lien', false: 'Une fiche PDF'},
              value: _byLink,
              onChanged: (byLink) => setState(() => _byLink = byLink),
            ),
            // Whoever sent one knows what it is.
            if (!_byLink || sitting == null)
              Text(
                _byLink
                    ? "La personne l'ouvre sur son téléphone, sans rien installer : les consignes, "
                          'qui appeler, et de quoi cocher repas, sorties et prises. Tu vois ce '
                          "qu'elle coche. Après le retour, le lien ne marche plus."
                    : 'Une page à imprimer ou à envoyer. Ses allergies, ses maladies et ses '
                          'traitements prévus y sont déjà.',
                style: small,
              ),
          ],
        ),
        if (_byLink)
          LabeledField(
            label: 'Qui garde $name ?',
            child: TextField(
              controller: _sitter,
              textCapitalization: TextCapitalization.words,
              maxLength: 40,
              decoration: const InputDecoration(hintText: 'Son prénom', counterText: ''),
            ),
          ),
        DateField(
          label: 'Départ',
          isOptional: !_byLink,
          date: _from,
          onChanged: (date) => setState(() => _from = date),
        ),
        DateField(
          label: 'Retour',
          isOptional: !_byLink,
          date: _until,
          onChanged: (date) => setState(() => _until = date),
        ),
        if (_byLink && others.isNotEmpty)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LabeledField(
                label: 'Garder aussi',
                child: Wrap(
                  spacing: 8,
                  children: [
                    for (final pet in others)
                      FilterChip(
                        label: Text(pet.name),
                        // The theme only knows about the other kind of chip.
                        labelStyle: _others.contains(pet.id)
                            ? Theme.of(context).chipTheme.secondaryLabelStyle
                            : null,
                        selected: _others.contains(pet.id),
                        onSelected: (selected) => setState(
                          () => selected ? _others.add(pet.id) : _others.remove(pet.id),
                        ),
                      ),
                  ],
                ),
              ),
              for (final pet in others)
                if (_others.contains(pet.id) && pet.care.meals == null && pet.care.habits == null)
                  Text(
                    "Rien n'est encore écrit pour ${pet.name}. Ses consignes se remplissent dans "
                    'sa fiche, avec « Faire garder ».',
                    style: small,
                  ),
            ],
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
      ],
    );
  }
}

/// The link that was sent: how long it works, what it opens, and sending it again.
class _LinkCard extends StatelessWidget {
  const _LinkCard(this.sitting, {required this.onSend});

  final Sitting sitting;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) => Material(
    // A card has the color of the form it would lie on.
    color: Theme.of(context).colorScheme.surfaceContainerHighest,
    borderRadius: BorderRadius.circular(16),
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        ListTile(
          leading: const Icon(Icons.link),
          title: Text('${sitting.sitter} a un lien'),
          subtitle: Text('${capitalized(sitting.daysLabel)}. Il cesse de marcher ensuite.'),
        ),
        ListTile(
          leading: const Icon(Icons.visibility_outlined),
          title: const Text('Voir sa page'),
          trailing: const LineEnd.page(),
          onTap: () {
            final router = GoRouter.of(context);
            Navigator.of(context).pop();
            router.push('/garde/${sitting.secret}?apercu');
          },
        ),
        ListTile(
          leading: const Icon(Icons.send_outlined),
          title: const Text('Renvoyer le lien'),
          onTap: onSend,
        ),
      ],
    ),
  );
}
