import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../documents.dart';
import '../error_message.dart';
import '../models/pet_document.dart';
import '../providers/documents_provider.dart';
import '../providers/offline_provider.dart';
import 'document_tile.dart';
import 'inline_error.dart';
import 'labeled_field.dart';

/// What changes in a record's documents while its form is open. Nothing is sent
/// or deleted until the form is saved.
class DocumentsDraft {
  DocumentsDraft({required this.petId, required this.record});

  final String petId;
  final DocumentRecord record;
  final _added = <PickedDocument>[];
  final _removed = <PetDocument>[];

  /// Each change is forgotten once made, so saving again after a failure only
  /// does what is left.
  Future<void> save(ProviderContainer container) async {
    if (_added.isEmpty && _removed.isEmpty) return;
    // Unlike the rest of the form, files can't be kept for later. Known in a moment here,
    // when sending one would first be tried again and again.
    if (container.read(copyDateProvider) != null) {
      await container.refresh(documentsProvider(petId).future).then((_) {}, onError: (_) {});
      if (container.read(copyDateProvider) != null) {
        throw const RejectedDocument(
          'Hors ligne, les photos et documents ne peuvent pas partir. Enregistre sans eux, tu '
          'les ajouteras plus tard.',
        );
      }
    }
    final repository = container.read(documentsRepositoryProvider);
    try {
      while (_added.isNotEmpty) {
        await repository.add(_added.first, petId: petId, record: record);
        _added.removeAt(0);
      }
      while (_removed.isNotEmpty) {
        await repository.delete(_removed.first);
        _removed.removeAt(0);
      }
    } finally {
      container.invalidate(documentsProvider(petId));
    }
  }
}

/// The documents of a record, inside its form.
class DocumentsField extends ConsumerStatefulWidget {
  const DocumentsField(this.draft, {this.label = 'Documents', super.key});

  final DocumentsDraft draft;
  final String label;

  @override
  ConsumerState<DocumentsField> createState() => _DocumentsFieldState();
}

class _DocumentsFieldState extends ConsumerState<DocumentsField> {
  String? _error;

  Future<void> _attempt(Future<void> Function() action) async {
    setState(() => _error = null);
    try {
      await action();
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    }
  }

  Future<void> _add() => _attempt(() async {
    final origin = await showDocumentOriginSheet(context);
    if (origin == null || !mounted) return;
    final picked = await ref.read(documentPickerProvider)(origin);
    if (mounted) setState(() => widget.draft._added.addAll(picked));
  });

  @override
  Widget build(BuildContext context) {
    final draft = widget.draft;
    final documents = ref.watch(documentsProvider(draft.petId));
    final tiles = [
      for (final document in documents.value ?? const <PetDocument>[])
        if (document.record == draft.record && !draft._removed.contains(document))
          DocumentTile(
            isImage: document.isImage,
            name: document.name,
            onTap: () => _attempt(() => openDocument(context, document)),
            onRemove: () => setState(() => draft._removed.add(document)),
          ),
      for (final picked in draft._added)
        DocumentTile(
          isImage: picked.isImage,
          name: picked.name,
          onRemove: () => setState(() => draft._added.remove(picked)),
        ),
    ];
    return LabeledField(
      label: widget.label,
      isOptional: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ...tiles,
          if (_error != null) InlineError(_error!),
          TextButton.icon(
            onPressed: _add,
            // Lined up with the fields above.
            style: TextButton.styleFrom(padding: const EdgeInsets.only(right: 12)),
            icon: const Icon(Icons.attach_file, size: 20),
            label: const Text('Joindre une photo ou un PDF'),
          ),
        ],
      ),
    );
  }
}
