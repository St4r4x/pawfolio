import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../album.dart';
import '../../error_message.dart';
import '../../formatting.dart';
import '../../models/pet_document.dart';
import '../../providers/documents_provider.dart';
import '../../providers/pet_records_provider.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/async_body.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/document_tile.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/labeled_field.dart';
import '../../widgets/peek.dart';
import '../../widgets/quick_action.dart';
import '../../widgets/record_tile.dart';
import '../../widgets/swipe_actions.dart';
import 'records_scaffold.dart';

/// Every document of a pet, whether or not it came with a record.
class DocumentsScreen extends ConsumerStatefulWidget {
  const DocumentsScreen({required this.petId, super.key});

  final String petId;

  @override
  ConsumerState<DocumentsScreen> createState() => _DocumentsScreenState();
}

class _DocumentsScreenState extends ConsumerState<DocumentsScreen> {
  bool _busy = false;

  /// Runs [action] with a progress bar at the top. A failure is explained at the
  /// bottom, even once this page is closed.
  Future<void> _run(Future<void> Function(ProviderContainer container) action) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await action(container);
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(error))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _add() async {
    final origin = await showDocumentOriginSheet(context);
    if (origin == null || !mounted) return;
    await _run((container) async {
      try {
        for (final file in await container.read(documentPickerProvider)(origin)) {
          await container.read(documentsRepositoryProvider).add(file, petId: widget.petId);
        }
      } finally {
        // Some may have been sent before a failure.
        container.invalidate(documentsProvider(widget.petId));
      }
    });
  }

  Future<void> _open(PetDocument document) => _run((_) => openDocument(context, document));

  Future<void> _share(PetDocument document) =>
      _run((container) => container.read(documentSharerProvider)(document));

  Future<void> _rename(PetDocument document) => showFormSheet(context, _RenameForm(document));

  Peek _peek(PetDocument document) => Peek(
    title: document.name,
    // Large enough to tell two prescriptions apart, without opening them.
    picture: document.picture == null ? null : DocumentPreview(document, size: 280),
    actions: [
      QuickAction(Icons.open_in_full, 'Ouvrir', () => _open(document)),
      QuickAction(Icons.ios_share, 'Partager', () => _share(document)),
      QuickAction(Icons.edit_outlined, 'Renommer', () => _rename(document)),
      QuickAction(Icons.delete_outline, 'Supprimer', () => _delete(document), destructive: true),
    ],
  );

  Future<void> _delete(PetDocument document) async {
    final confirmed = await confirm(
      context,
      title: 'Supprimer ce document ?',
      message: '« ${document.name} » sera supprimé définitivement.',
    );
    if (!confirmed || !mounted) return;
    await _run((container) async {
      await container.read(documentsRepositoryProvider).delete(document);
      container.invalidate(documentsProvider(widget.petId));
    });
  }

  @override
  Widget build(BuildContext context) {
    final records = ref.watch(petRecordsProvider(widget.petId)).value;
    return RecordsScaffold(
      title: 'Documents',
      petId: widget.petId,
      onAdd: _busy ? null : _add,
      body: Column(
        children: [
          if (_busy) const LinearProgressIndicator(semanticsLabel: 'En cours'),
          Expanded(
            child: AsyncBody(
              value: ref.watch(documentsProvider(widget.petId)).whenData(papersIn),
              onRetry: () => ref.invalidate(documentsProvider(widget.petId)),
              empty: const EmptyState(
                illustration: Icon(Icons.folder_open_outlined, size: 64),
                title: 'Aucun document',
                subtitle: 'Garde ici ordonnances, analyses et passeport, en photo ou en PDF.',
              ),
              builder: (documents) => RecordList(
                tiles: [
                  for (final document in documents)
                    SwipeActions(
                      key: ValueKey(document.id),
                      // Not without asking: this one can't be undone.
                      toLeft: QuickAction(
                        Icons.delete_outline,
                        'Supprimer',
                        () => _delete(document),
                        destructive: true,
                      ),
                      child: Peekable(
                        peek: () => _peek(document),
                        child: DocumentTile(
                          kind: document.kind,
                          preview: DocumentPreview(document),
                          name: document.name,
                          details: switch (_recordLabel(records, document.record)) {
                            final label? => '$label · ${shortDate(document.createdAt)}',
                            null => 'Ajouté le ${shortDate(document.createdAt)}',
                          },
                          onTap: () => _open(document),
                          onShare: () => _share(document),
                          onRename: () => _rename(document),
                          onRemove: () => _delete(document),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A document is named after its file, or after the day of a photo: rarely what
/// it is about.
class _RenameForm extends StatefulWidget {
  const _RenameForm(this.document);

  final PetDocument document;

  @override
  State<_RenameForm> createState() => _RenameFormState();
}

class _RenameFormState extends State<_RenameForm> {
  late final _name = TextEditingController(text: widget.document.name);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppFormSheet(
    title: 'Renommer le document',
    validate: () => _name.text.trim().isEmpty ? 'Indique un nom.' : null,
    onSave: (container) async {
      await container
          .read(documentsRepositoryProvider)
          .rename(widget.document, _name.text.trim());
      container.invalidate(documentsProvider(widget.document.petId));
    },
    fields: [
      LabeledField(
        label: 'Nom',
        child: TextField(
          controller: _name,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
        ),
      ),
    ],
  );
}

/// The name of the record a document came with, unless it is gone.
String? _recordLabel(PetRecords? records, DocumentRecord? record) {
  if (records == null || record == null) return null;
  return switch (record.source) {
    DocumentSource.vaccination =>
      records.vaccinations.where((row) => row.id == record.id).firstOrNull?.name,
    DocumentSource.treatment =>
      records.treatments.where((row) => row.id == record.id).firstOrNull?.name,
    DocumentSource.vetVisit =>
      records.vetVisits.where((row) => row.id == record.id).firstOrNull?.reason,
    DocumentSource.journal =>
      records.journal.where((row) => row.id == record.id).firstOrNull?.symptom.label,
  };
}
