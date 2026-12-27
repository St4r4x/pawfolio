import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../doses.dart';
import '../../../formatting.dart';
import '../../../heats.dart';
import '../../../models/pet.dart';
import '../../../models/pet_document.dart';
import '../../../models/treatment.dart';
import '../../../providers/pet_records_provider.dart';
import '../../../providers/pets_provider.dart';
import '../../../weights.dart';
import '../../../widgets/choice_chips.dart';
import '../../../widgets/load_error.dart';
import '../../../widgets/record_icons.dart';
import '../../../widgets/record_tile.dart';
import '../../../widgets/section_title.dart';
import '../../../widgets/skeleton.dart';
import '../../records/record_gestures.dart';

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

typedef _Entry = ({
  _Kind kind,

  /// Null for that of its [_Kind].
  IconData? icon,
  DateTime date,
  String title,
  List<String> details,
  Object record,
});

/// Everything done for [pet] so far, most recent first.
List<_Entry> _pastEntries(Pet pet, PetRecords records) {
  String? documentCount(DocumentSource source, String id) =>
      documentCountLabel(records.documents, (source: source, id: id));

  final entries = <_Entry>[
    for (final vaccination in records.vaccinations)
      (
        kind: _Kind.vaccination,
        icon: null,
        date: vaccination.dateAdministered,
        title: vaccination.name,
        details: [
          'Vaccin',
          if (vaccination.price case final price?) priceLabel(price),
          ?vaccination.notes,
          ?documentCount(DocumentSource.vaccination, vaccination.id),
        ],
        record: vaccination,
      ),
    for (final treatment in records.treatments)
      (
        kind: _Kind.treatment,
        icon: null,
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
        record: treatment,
      ),
    for (final visit in records.vetVisits)
      (
        kind: _Kind.visit,
        icon: null,
        date: visit.visitDate,
        title: visit.reason,
        details: [
          'Rendez-vous',
          if (visit.price case final price?) priceLabel(price),
          ?visit.notes,
          ?documentCount(DocumentSource.vetVisit, visit.id),
        ],
        record: visit,
      ),
    for (final weight in records.weights)
      (
        kind: _Kind.weight,
        icon: null,
        date: weight.recordedAt,
        title: WeightUnit.of(pet.species).label(weight.weightKg),
        details: ['Poids'],
        record: weight,
      ),
    for (final entry in records.journal)
      (
        kind: _Kind.journal,
        icon: symptomIcon(entry.symptom),
        date: entry.date,
        title: entry.symptom.label,
        details: ['Journal', ?entry.notes, ?documentCount(DocumentSource.journal, entry.id)],
        record: entry,
      ),
    for (final heat in records.heats)
      (
        kind: _Kind.heat,
        icon: null,
        date: heat.startedOn,
        title: 'Chaleurs',
        details: [?heat.lengthLabel, ?heat.notes],
        record: heat,
      ),
  ];
  return entries.where((entry) => daysUntil(entry.date) <= 0).toList()
    ..sort((a, b) => b.date.compareTo(a.date));
}

/// The last things done for a pet, on its page. The rest is on [HistoryScreen].
class LatestHistory extends StatelessWidget {
  const LatestHistory({required this.pet, required this.records, super.key});

  final Pet pet;
  final PetRecords records;

  static const _shown = 3;

  @override
  Widget build(BuildContext context) {
    final past = _pastEntries(pet, records);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          'Historique',
          action: past.length <= _shown
              ? null
              : TextButton(
                  onPressed: () => context.push('/pets/${pet.id}/historique'),
                  child: const Text('Tout voir'),
                ),
        ),
        if (past.isEmpty)
          Text(
            pet.isInMemory
                ? 'Rien de noté.'
                : "Rien pour l'instant. Commence par le dernier vaccin ou le poids du jour.",
            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
          )
        else
          TileCard(
            tiles: [
              for (final entry in past.take(_shown))
                _EntryTile(
                  entry,
                  date: entry.date.year == past.first.date.year
                      ? dayMonth(entry.date)
                      : shortDate(entry.date),
                ),
            ],
          ),
      ],
    );
  }
}

/// Everything done for a pet so far, most recent first, grouped by year.
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({required this.petId, super.key});

  final String petId;

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  /// The only kind of record shown, or null for all of them.
  _Kind? _kind;

  @override
  Widget build(BuildContext context) {
    final petId = widget.petId;
    final pet = ref.watch(petsProvider).value?.where((pet) => pet.id == petId).firstOrNull;
    final records = ref.watch(petRecordsProvider(petId));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Historique'),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            tooltip: "Chercher dans l'historique",
            onPressed: () => Navigator.of(context).push<void>(
              MaterialPageRoute(builder: (_) => _HistorySearch(petId)),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => refreshPetRecords(ref, petId),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          children: records.when(
            skipLoadingOnReload: true,
            loading: () => [Skeleton.list(lines: 6)],
            error: (error, _) => [
              LoadError(error: error, onRetry: () => refreshPetRecords(ref, petId)),
            ],
            data: (records) => _build(pet == null ? const [] : _pastEntries(pet, records)),
          ),
        ),
      ),
    );
  }

  List<Widget> _build(List<_Entry> past) {
    final kinds = {for (final entry in past) entry.kind};
    // Its last record may have been deleted since it was chosen.
    final kind = kinds.contains(_kind) ? _kind : null;
    return [
      if (kinds.length > 1)
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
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
      if (past.isEmpty) const Text('Rien de noté.'),
      _ByYear([
        for (final entry in past)
          if (kind == null || entry.kind == kind) entry,
      ]),
    ];
  }
}

/// One thing done. Tapping it opens it for editing.
class _EntryTile extends StatelessWidget {
  const _EntryTile(this.entry, {required this.date});

  final _Entry entry;
  final String date;

  @override
  Widget build(BuildContext context) => RecordGestures(
    entry.record,
    child: RecordTile(
      icon: entry.icon ?? entry.kind.icon,
      title: entry.title,
      details: entry.details,
      date: date,
      onEdit: () => editRecord(context, entry.record),
    ),
  );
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
            key: ValueKey(year),
            tiles: [
              for (final entry in entries)
                _EntryTile(entry, date: dayMonth(entry.date)),
            ],
          ),
          const SizedBox(height: 20),
        ],
      ],
    );
  }
}

/// Answers "when was it given Milbemax?" as the name is typed.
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
