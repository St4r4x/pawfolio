import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../error_message.dart';
import '../../export/pet_exporter.dart';
import '../../formatting.dart';
import '../../models/journal_entry.dart';
import '../../models/pet_document.dart';
import '../../providers/clock_provider.dart';
import '../../providers/documents_provider.dart';
import '../../providers/journal_provider.dart';
import '../../providers/pets_provider.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/async_body.dart';
import '../../widgets/document_tile.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/record_icons.dart';
import '../../widgets/record_tile.dart';
import 'journal_form.dart';
import 'record_gestures.dart';
import 'records_scaffold.dart';

/// What happened between two visits, for the vet to read.
class JournalScreen extends ConsumerWidget {
  const JournalScreen({required this.petId, super.key});

  final String petId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // A detail that can wait: the list doesn't.
    final documents = ref.watch(documentsProvider(petId)).value ?? const <PetDocument>[];
    return RecordsScaffold(
      title: 'Journal',
      petId: petId,
      onAdd: () => showFormSheet(context, JournalForm(petId: petId)),
      body: AsyncBody(
        value: ref.watch(journalProvider(petId)),
        onRetry: () => ref.invalidate(journalProvider(petId)),
        empty: const EmptyState(
          illustration: Icon(Icons.edit_note, size: 64),
          title: 'Rien de noté',
          subtitle:
              'Un vomissement, une patte qui boite, moins faim que d\'habitude : note-le ici, avec '
              'une photo ou une courte vidéo, pour le montrer à ton véto.',
        ),
        builder: (entries) {
          final byMonth = <String, List<JournalEntry>>{};
          for (final entry in entries) {
            byMonth.putIfAbsent(capitalized(monthLabel(entry.date)), () => []).add(entry);
          }
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              _ForTheVet(petId: petId, entries: entries),
              const SizedBox(height: 24),
              for (final MapEntry(key: month, value: entries) in byMonth.entries) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    month,
                    style: Theme.of(context).textTheme.labelMedium!.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                TileCard(
                  key: ValueKey(month),
                  tiles: [
                    for (final entry in entries)
                      RecordGestures(
                        entry,
                        child: _EntryTile(
                          entry,
                          documents: [
                            for (final document in documents)
                              if (document.record == (source: DocumentSource.journal, id: entry.id))
                                document,
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// The answer to "since when, and how often?", and the ways to reach a vet.
class _ForTheVet extends ConsumerStatefulWidget {
  const _ForTheVet({required this.petId, required this.entries});

  final String petId;
  final List<JournalEntry> entries;

  @override
  ConsumerState<_ForTheVet> createState() => _ForTheVetState();
}

class _ForTheVetState extends ConsumerState<_ForTheVet> {
  bool _sending = false;

  Future<void> _send() async {
    final pet = ref.read(petsProvider).value?.where((pet) => pet.id == widget.petId).firstOrNull;
    if (pet == null) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _sending = true);
    try {
      await ref.read(petExporterProvider)(pet, 'pdf');
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(error))));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final recent = recentSymptoms(widget.entries, now: ref.watch(clockProvider)());
    // In line with the text above.
    final style = TextButton.styleFrom(padding: const EdgeInsets.only(right: 12));
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (recent.isNotEmpty) ...[
              Text('Ces $recentDays derniers jours', style: text.bodySmall),
              for (final (symptom, count) in recent)
                Text('${symptom.label}, $count fois', style: text.titleMedium),
            ] else
              Text('À montrer à ton véto, ou à lui envoyer avant.', style: text.bodySmall),
            Wrap(
              spacing: 12,
              children: [
                TextButton.icon(
                  style: style,
                  onPressed: _sending ? null : _send,
                  icon: _sending
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.ios_share, size: 20),
                  label: Text(_sending ? 'Préparation…' : 'Envoyer au véto'),
                ),
                TextButton.icon(
                  style: style,
                  onPressed: () => context.push('/urgence'),
                  icon: const Icon(Icons.emergency_outlined, size: 20),
                  label: const Text('Urgence'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// One entry, in full: the notes are what the vet reads, and the photos and videos what they
/// look at.
class _EntryTile extends StatelessWidget {
  const _EntryTile(this.entry, {required this.documents});

  final JournalEntry entry;
  final List<PetDocument> documents;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      RecordTile(
        icon: symptomIcon(entry.symptom),
        title: entry.symptom.label,
        details: [
          if (entry.time case final time?) timeLabel(time),
          ?entry.notes,
        ],
        date: dayMonth(entry.date),
        maxLines: null,
        onEdit: () => editRecord(context, entry),
      ),
      if (documents.isNotEmpty)
        Padding(
          // Lined up with the text above.
          padding: const EdgeInsets.fromLTRB(72, 0, 16, 12),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final document in documents) _Picture(document)],
          ),
        ),
    ],
  );
}

class _Picture extends StatelessWidget {
  const _Picture(this.document);

  final PetDocument document;

  Future<void> _open(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await openDocument(context, document);
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(error))));
    }
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: 'Ouvrir ${document.name}',
    child: InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => _open(context),
      child: DocumentPreview(document, size: 72),
    ),
  );
}
