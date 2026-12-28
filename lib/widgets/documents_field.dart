import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../documents.dart';
import '../error_message.dart';
import '../models/pet_document.dart';
import '../providers/documents_provider.dart';
import '../providers/offline_provider.dart';
import '../providers/videos_provider.dart';
import '../videos.dart';
import 'document_tile.dart';
import 'inline_error.dart';
import 'labeled_field.dart';
import 'video_passage_page.dart';

/// What changes in a record's documents while its form is open. Nothing is sent
/// or deleted until the form is saved.
class DocumentsDraft {
  DocumentsDraft({required this.petId, required this.record});

  final String petId;
  final DocumentRecord record;
  final _added = <PickedDocument>[];
  final _removed = <PetDocument>[];

  /// The videos being made ready to be sent.
  final _preparing = <Future<void>>[];

  /// Adds [video] once it is ready. The form can be saved in the meantime: that waits for it.
  Future<void> _prepare(Future<PickedDocument> video) async {
    final ready = video.then(_added.add);
    _preparing.add(ready);
    try {
      await ready;
    } finally {
      _preparing.remove(ready);
    }
  }

  /// Each change is forgotten once made, so saving again after a failure only
  /// does what is left.
  Future<void> save(ProviderContainer container) async {
    await Future.wait(_preparing);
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
  const DocumentsField(
    this.draft, {
    this.label = 'Documents',
    this.takesVideos = false,
    this.hint,
    super.key,
  });

  final DocumentsDraft draft;
  final String label;
  final bool takesVideos;

  /// Advice about what to add.
  final String? hint;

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
    final origin = await showDocumentOriginSheet(context, orVideo: widget.takesVideos);
    if (origin == null || !mounted) return;
    if (origin.isVideo) return _addVideo(origin);
    final picked = await ref.read(documentPickerProvider)(origin);
    if (mounted) setState(() => widget.draft._added.addAll(picked));
  });

  Future<void> _addVideo(DocumentOrigin origin) async {
    final tools = ref.read(videoToolsProvider);
    final path = await ref.read(videoPickerProvider)(origin);
    if (path == null) return;
    Duration? from = Duration.zero;
    final Duration length;
    try {
      setState(() => _isOpening = true);
      length = await tools.lengthOf(path);
    } catch (error) {
      debugPrint('Could not read a video: $error');
      await tools.forget(path);
      throw const RejectedDocument('Cette vidéo ne peut pas être lue ici.');
    } finally {
      if (mounted) setState(() => _isOpening = false);
    }
    if (!mounted) return tools.forget(path);
    if (!canBeKeptWhole(length)) {
      from = await choosePassage(context, path: path, length: length);
    }
    if (from == null || !mounted) return tools.forget(path);
    final ready = widget.draft._prepare(readyVideo(tools, path, length: length, from: from));
    setState(() {});
    try {
      await ready;
    } finally {
      if (mounted) setState(() {});
    }
  }

  /// A video was chosen, which a browser takes a moment to read.
  bool _isOpening = false;

  @override
  Widget build(BuildContext context) {
    final draft = widget.draft;
    final preparing = max(draft._preparing.length, _isOpening ? 1 : 0);
    final documents = ref.watch(documentsProvider(draft.petId));
    final tiles = [
      for (final document in documents.value ?? const <PetDocument>[])
        if (document.record == draft.record && !draft._removed.contains(document))
          DocumentTile(
            kind: document.kind,
            preview: document.kind == DocumentKind.video ? DocumentPreview(document) : null,
            name: document.name,
            onTap: () => _attempt(() => openDocument(context, document)),
            onRemove: () => setState(() => draft._removed.add(document)),
          ),
      for (final picked in draft._added)
        DocumentTile(
          kind: picked.kind,
          name: picked.name,
          onRemove: () => setState(() => draft._added.remove(picked)),
        ),
      for (var count = 0; count < preparing; count++) const _PreparingTile(),
    ];
    return LabeledField(
      label: widget.label,
      isOptional: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.hint case final hint?)
            Text(hint, style: Theme.of(context).textTheme.bodySmall),
          ...tiles,
          if (_error != null) InlineError(_error!),
          TextButton.icon(
            onPressed: _add,
            // Lined up with the fields above.
            style: TextButton.styleFrom(padding: const EdgeInsets.only(right: 12)),
            icon: const Icon(Icons.attach_file, size: 20),
            label: Text(
              widget.takesVideos ? 'Ajouter une photo ou une vidéo' : 'Joindre une photo ou un PDF',
            ),
          ),
        ],
      ),
    );
  }
}

/// Where a video will be once it is light enough to be sent.
class _PreparingTile extends StatelessWidget {
  const _PreparingTile();

  @override
  Widget build(BuildContext context) => const ListTile(
    contentPadding: EdgeInsets.zero,
    leading: SizedBox.square(
      dimension: 40,
      child: Center(
        child: SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2)),
      ),
    ),
    title: Text('Préparation de la vidéo…'),
  );
}
