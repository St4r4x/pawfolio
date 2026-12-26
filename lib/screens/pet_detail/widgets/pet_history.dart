import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../doses.dart';
import '../../../formatting.dart';
import '../../../heats.dart';
import '../../../models/pet.dart';
import '../../../models/pet_document.dart';
import '../../../models/treatment.dart';
import '../../../providers/pet_records_provider.dart';
import '../../../providers/pets_provider.dart';
import '../../../weights.dart';
import '../../../widgets/app_form_sheet.dart';
import '../../../widgets/choice_chips.dart';
import '../../../widgets/record_tile.dart';
import '../../records/heat_form.dart';
import '../../records/journal_form.dart';
import '../../records/treatment_form.dart';
import '../../records/vaccination_form.dart';
import '../../records/vet_visit_form.dart';
import '../../records/weight_form.dart';

enum _Kind {
  vaccination('Vaccins', Icons.vaccines_outlined),
  treatment('Traitements', Icons.medication_outlined),
  visit('Rendez-vous', Icons.medical_services_outlined),
  weight('Poids', Icons.monitor_weight_outlined),
  journal('Journal', Icons.edit_note),
  heat('Chaleurs', Icons.female);

  const _Kind(this.label, this.icon);

  final String label;
  final IconData icon;
}

typedef _Entry = ({_Kind kind, DateTime date, String title, List<String> details, Widget form});

/// Everything done for a pet so far, most recent first, grouped by year.
/// Tapping a line opens it for editing.
class PetHistory extends StatefulWidget {
  const PetHistory({required this.pet, required this.records, super.key});

  final Pet pet;
  final PetRecords records;

  @override
  State<PetHistory> createState() => _PetHistoryState();
}

/// Everything done for [pet] so far, most recent first.
List<_Entry> _pastEntries(Pet pet, PetRecords records) {
  final petId = pet.id;
  String? documentCount(DocumentSource source, String id) =>
      documentCountLabel(records.documents, (source: source, id: id));

  final entries = <_Entry>[
    for (final vaccination in records.vaccinations)
      (
        kind: _Kind.vaccination,
        date: vaccination.dateAdministered,
        title: vaccination.name,
        details: [
          'Vaccin',
          if (vaccination.price case final price?) priceLabel(price),
          ?vaccination.notes,
          ?documentCount(DocumentSource.vaccination, vaccination.id),
        ],
        form: VaccinationForm(petId: petId, existing: vaccination),
      ),
    for (final treatment in records.treatments)
      (
        kind: _Kind.treatment,
        date: treatment.dateGiven,
        title: treatment.name,
        details: [
          treatmentTypeLabels[treatment.type] ?? 'Traitement',
          ?treatment.amount,
          if (treatment.isCourse) treatment.periodLabel,
          if (treatment.price case final price?) priceLabel(price),
          ?treatment.notes,
          ?documentCount(DocumentSource.treatment, treatment.id),
        ],
        form: TreatmentForm(petId: petId, existing: treatment),
      ),
    for (final visit in records.vetVisits)
      (
        kind: _Kind.visit,
        date: visit.visitDate,
        title: visit.reason,
        details: [
          'Rendez-vous',
          if (visit.price case final price?) priceLabel(price),
          ?visit.notes,
          ?documentCount(DocumentSource.vetVisit, visit.id),
        ],
        form: VetVisitForm(petId: petId, existing: visit),
      ),
    for (final weight in records.weights)
      (
        kind: _Kind.weight,
        date: weight.recordedAt,
        title: WeightUnit.of(pet.species).label(weight.weightKg),
        details: ['Poids'],
        form: WeightForm(petId: petId, existing: weight),
      ),
    for (final entry in records.journal)
      (
        kind: _Kind.journal,
        date: entry.date,
        title: entry.symptom.label,
        details: ['Journal', ?entry.notes, ?documentCount(DocumentSource.journal, entry.id)],
        form: JournalForm(petId: petId, existing: entry),
      ),
    for (final heat in records.heats)
      (
        kind: _Kind.heat,
        date: heat.startedOn,
        title: 'Chaleurs',
        details: [?heat.lengthLabel, ?heat.notes],
        form: HeatForm(petId: petId, existing: heat),
      ),
  ];
  return entries.where((entry) => daysUntil(entry.date) <= 0).toList()
    ..sort((a, b) => b.date.compareTo(a.date));
}

class _PetHistoryState extends State<PetHistory> {
  /// The only kind of record shown, or null for all of them.
  _Kind? _kind;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final past = _pastEntries(widget.pet, widget.records);
    final kinds = {for (final entry in past) entry.kind};
    // Its last record may have been deleted since it was chosen.
    final kind = kinds.contains(_kind) ? _kind : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text('Historique', style: theme.textTheme.titleLarge),
              ),
            ),
            if (past.length > 1)
              IconButton(
                icon: const Icon(Icons.search),
                tooltip: "Chercher dans l'historique",
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(builder: (_) => _HistorySearch(widget.pet.id)),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (kinds.length > 1)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: ChoiceChips<_Kind?>(
              options: {
                null: 'Tout',
                for (final kind in _Kind.values)
                  if (kinds.contains(kind)) kind: kind.label,
              },
              value: kind,
              onChanged: (kind) => setState(() => _kind = kind),
            ),
          ),
        if (past.isEmpty)
          Text(
            widget.pet.isInMemory
                ? 'Rien de noté.'
                : "Rien pour l'instant. Commence par le dernier vaccin ou le poids du jour.",
            style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
          ),
        _ByYear([
          for (final entry in past)
            if (kind == null || entry.kind == kind) entry,
        ]),
      ],
    );
  }
}

/// [entries], under the year they are from.
class _ByYear extends StatelessWidget {
  const _ByYear(this.entries);

  final List<_Entry> entries;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final byYear = <int, List<_Entry>>{};
    for (final entry in entries) {
      byYear.putIfAbsent(entry.date.year, () => []).add(entry);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final MapEntry(key: year, value: entries) in byYear.entries) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              '$year',
              style: theme.textTheme.labelMedium!.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          TileCard(
            tiles: [
              for (final entry in entries)
                RecordTile(
                  icon: entry.kind.icon,
                  title: entry.title,
                  details: entry.details,
                  date: dayMonth(entry.date),
                  onEdit: () => showFormSheet(context, entry.form),
                ),
            ],
          ),
          const SizedBox(height: 20),
        ],
      ],
    );
  }
}

/// Answers "when was it given Milbemax?" as the name is typed. A page of its own: the
/// keyboard would hide the history, at the bottom of the pet's.
class _HistorySearch extends ConsumerStatefulWidget {
  const _HistorySearch(this.petId);

  final String petId;

  @override
  ConsumerState<_HistorySearch> createState() => _HistorySearchState();
}

class _HistorySearchState extends ConsumerState<_HistorySearch> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pet = ref
        .watch(petsProvider)
        .value
        ?.where((pet) => pet.id == widget.petId)
        .firstOrNull;
    final records = ref.watch(petRecordsProvider(widget.petId)).value;
    final searched = plainText(_search.text).split(' ');
    // Every word, in any order: "milbemax mars" is a fine question.
    bool matches(_Entry entry) {
      final text = plainText([entry.title, ...entry.details, monthLabel(entry.date)].join(' '));
      return searched.every(text.contains);
    }

    final found = pet == null || records == null
        ? const <_Entry>[]
        : _pastEntries(pet, records).where(matches).toList();
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsets.only(right: 20),
          child: TextField(
            controller: _search,
            autofocus: true,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Milbemax, rage, boiterie…',
              fillColor: theme.colorScheme.surfaceContainer,
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close, size: 20),
                      tooltip: 'Effacer la recherche',
                      onPressed: () => setState(_search.clear),
                    ),
            ),
            onChanged: (_) => setState(() {}),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (found.isEmpty)
            Text(
              'Rien trouvé dans l\'historique${pet == null ? '' : ' de ${pet.name}'}.',
              style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
            )
          else
            _ByYear(found),
        ],
      ),
    );
  }
}
