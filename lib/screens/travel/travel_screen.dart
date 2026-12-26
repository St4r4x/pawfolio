import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../documents.dart';
import '../../error_message.dart';
import '../../models/pet.dart';
import '../../models/pet_document.dart';
import '../../providers/clock_provider.dart';
import '../../providers/documents_provider.dart';
import '../../providers/link_opener_provider.dart';
import '../../providers/pet_records_provider.dart';
import '../../providers/pets_provider.dart';
import '../../theme.dart';
import '../../travel.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/choice_chips.dart';
import '../../widgets/date_field.dart';
import '../../widgets/document_tile.dart';
import '../../widgets/inline_error.dart';
import '../../widgets/labeled_field.dart';
import '../../widgets/load_error.dart';
import '../../widgets/pet_avatar.dart';
import '../../widgets/record_tile.dart';
import '../home/widgets/pet_form.dart';

/// What a dog or a cat has, and what it lacks, to cross a border.
class TravelScreen extends ConsumerStatefulWidget {
  const TravelScreen({required this.petId, super.key});

  final String petId;

  @override
  ConsumerState<TravelScreen> createState() => _TravelScreenState();
}

class _TravelScreenState extends ConsumerState<TravelScreen> {
  Destination _destination = Destination.europe;
  DateTime? _departure;
  bool _busy = false;
  String? _error;

  /// Runs [action] with a progress bar at the top, and says below when it fails.
  Future<void> _run(Future<void> Function(ProviderContainer container) action) async {
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action(container);
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Named so that this page finds it, unlike a photo named after its day.
  Future<void> _addPassport() async {
    final origin = await showDocumentOriginSheet(context);
    if (origin == null || !mounted) return;
    await _run((container) async {
      try {
        for (final PickedDocument(:type, :bytes)
            in await container.read(documentPickerProvider)(origin)) {
          await container
              .read(documentsRepositoryProvider)
              .add(
                PickedDocument(name: 'Passeport', type: type, bytes: bytes),
                petId: widget.petId,
              );
        }
      } finally {
        // Some may have been sent before a failure.
        container.invalidate(documentsProvider(widget.petId));
      }
    });
  }

  /// What to do about [step], or null when there is nothing to do here.
  VoidCallback? _actionOf(TravelStep step, Pet pet, List<PetDocument> documents) =>
      switch ((step.need, step.status)) {
        (TravelNeed.microchip, TravelStatus.missing) => () => showFormSheet(
          context,
          PetForm(existing: pet),
        ),
        (TravelNeed.passport, TravelStatus.missing) => _addPassport,
        (TravelNeed.passport, _) => () => _run(
          (_) => openDocument(context, passportsIn(documents).first),
        ),
        (TravelNeed.rabies, _) => () => context.push('/pets/${pet.id}/vaccins'),
        (TravelNeed.dewormer, _) => () => context.push('/pets/${pet.id}/traitements'),
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    final pet = ref
        .watch(petsProvider)
        .value
        ?.where((pet) => pet.id == widget.petId)
        .firstOrNull;
    final now = ref.watch(clockProvider)();
    final abroad = _destination != Destination.france;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Prêt à voyager ?'),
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
      body: Column(
        children: [
          if (_busy) const LinearProgressIndicator(semanticsLabel: 'En cours'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
              children: [
                LabeledField(
                  label: 'Où vas-tu ?',
                  child: ChoiceChips(
                    options: {for (final place in Destination.values) place: place.label},
                    value: _destination,
                    onChanged: (place) => setState(() => _destination = place),
                  ),
                ),
                if (abroad) ...[
                  const SizedBox(height: 16),
                  DateField(
                    label: 'Départ (facultatif)',
                    date: _departure,
                    firstDate: DateUtils.dateOnly(now),
                    onChanged: (date) => setState(() => _departure = date),
                  ),
                ],
                const SizedBox(height: 24),
                if (pet != null)
                  ...ref
                      .watch(petRecordsProvider(widget.petId))
                      .when(
                        skipLoadingOnReload: true,
                        loading: () => const [Center(child: CircularProgressIndicator())],
                        error: (error, _) => [
                          LoadError(
                            error: error,
                            onRetry: () => refreshPetRecords(ref, widget.petId),
                          ),
                        ],
                        data: (records) => _stepsOf(pet, records, now),
                      ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _stepsOf(Pet pet, PetRecords records, DateTime now) {
    final theme = Theme.of(context);
    final steps = travelSteps(
      pet,
      destination: _destination,
      vaccinations: records.vaccinations,
      treatments: records.treatments,
      documents: records.documents,
      now: now,
      departure: _departure,
    );
    final officialPage = _destination.officialPage;
    return [
      _Verdict(travelVerdict(pet.name, steps)),
      const SizedBox(height: 12),
      TileCard(
        tiles: [
          for (final step in steps)
            _StepTile(step, onTap: _busy ? null : _actionOf(step, pet, records.documents)),
        ],
      ),
      if (_error case final error?) ...[const SizedBox(height: 12), InlineError(error)],
      const SizedBox(height: 20),
      for (final note in _notes)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(note, style: theme.textTheme.bodyMedium),
        ),
      if (officialPage != null) ...[
        const SizedBox(height: 4),
        OutlinedButton.icon(
          onPressed: _busy
              ? null
              : () => _run((container) => container.read(linkOpenerProvider)(officialPage)),
          icon: const Icon(Icons.open_in_new, size: 20),
          label: const Text('Voir les règles officielles'),
        ),
      ],
      const SizedBox(height: 20),
      Text(
        'Règles vérifiées en $travelRulesCheckedOn. Elles changent : vérifie-les avec ton véto '
        'avant de réserver.',
        style: theme.textTheme.bodySmall,
        textAlign: TextAlign.center,
      ),
    ];
  }

  List<String> get _notes => [
    if (_destination == Destination.elsewhere)
      'Chaque pays a aussi ses propres règles, parfois à préparer des mois à l’avance. Demande '
          "à ton véto et à l'ambassade.",
    if (_destination == Destination.unitedKingdom)
      'Il entre avec une compagnie et par un trajet agréés : demande-le avant de réserver.',
    if (_destination != Destination.france)
      "Quelqu'un d'autre l'emmène ? Il lui faut ton accord écrit, et tu dois faire le même "
          'voyage à 5 jours près.',
  ];
}

/// The color says whether something is left to do. Nothing is late here.
StatusTone _toneOf(BuildContext context, TravelStatus status) {
  final colors = StatusColors.of(context);
  return status == TravelStatus.ready ? colors.onTrack : colors.soon;
}

class _Verdict extends StatelessWidget {
  const _Verdict(this.verdict);

  final ({TravelStatus status, String title}) verdict;

  @override
  Widget build(BuildContext context) {
    final tone = _toneOf(context, verdict.status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(color: tone.soft, borderRadius: BorderRadius.circular(18)),
      child: Row(
        children: [
          Icon(
            verdict.status == TravelStatus.ready
                ? Icons.check_circle_outline
                : Icons.luggage_outlined,
            color: tone.strong,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Semantics(
              header: true,
              liveRegion: true,
              child: Text(
                verdict.title,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(color: tone.strong),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StepTile extends StatelessWidget {
  const _StepTile(this.step, {required this.onTap});

  final TravelStep step;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final TravelStep(:need, :status, :details) = step;
    final tone = _toneOf(context, status);
    final (icon, label) = switch (status) {
      TravelStatus.ready => (Icons.check, 'Fait'),
      TravelStatus.waiting => (Icons.hourglass_empty, 'Pas encore valable'),
      TravelStatus.missing => (Icons.priority_high, 'Manque'),
      TravelStatus.toPlan => (Icons.event_outlined, 'À prévoir'),
    };
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: tone.soft,
        foregroundColor: tone.strong,
        child: Icon(icon, size: 20, semanticLabel: label),
      ),
      title: Text(need.title),
      subtitle: Text(details),
      trailing: onTap == null
          ? null
          : Icon(
              // Vaccinations have a page of their own, where one is added.
              status == TravelStatus.missing && need != TravelNeed.rabies
                  ? Icons.add
                  : Icons.chevron_right,
              size: 20,
              color: colors.onSurfaceVariant,
            ),
      onTap: onTap,
    );
  }
}
