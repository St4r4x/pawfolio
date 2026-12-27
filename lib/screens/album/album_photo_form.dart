import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../error_message.dart';
import '../../models/pet_document.dart';
import '../../photo_details.dart';
import '../../providers/documents_provider.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/date_field.dart';
import '../../widgets/document_image.dart';
import '../../widgets/document_tile.dart';
import '../../widgets/labeled_field.dart';

/// Takes a photo for the album of a pet, or chooses some. One of them can be dated and told
/// about right away; several go straight to the album, each on its own day.
Future<void> addToAlbum(BuildContext context, String petId) async {
  // The page may be closed before the last one is sent.
  final container = ProviderScope.containerOf(context, listen: false);
  final messenger = ScaffoldMessenger.of(context);
  void say(String text, {Duration? duration}) => messenger
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(content: Text(text), duration: duration ?? const Duration(seconds: 4)),
    );

  final origin = await showDocumentOriginSheet(context, orPdf: false);
  if (origin == null) return;
  try {
    final photos = await container.read(albumPickerProvider)(origin);
    if (photos.isEmpty) return;
    if (photos case [final photo]) {
      if (context.mounted) await showFormSheet(context, AlbumPhotoForm.add(photo, petId: petId));
      return;
    }
    say('Envoi de ${photos.length} photos…', duration: const Duration(minutes: 10));
    final repository = container.read(documentsRepositoryProvider);
    var sent = 0;
    try {
      for (final (:file, :takenOn) in photos) {
        await repository.add(file, petId: petId, takenOn: takenOn);
        sent++;
      }
      say("${photos.length} photos ajoutées à l'album");
    } catch (error) {
      // For nobody to add twice those that are there.
      final already = sent == 0 ? '' : 'Envoyées : $sent sur ${photos.length}. ';
      say('$already${errorMessage(error)}');
    } finally {
      container.invalidate(documentsProvider(petId));
    }
  } catch (error) {
    say(errorMessage(error));
  }
}

/// When a photo was taken, and what to remember about it.
class AlbumPhotoForm extends ConsumerStatefulWidget {
  const AlbumPhotoForm.add(PickedPhoto this.picked, {required this.petId, super.key})
    : existing = null;

  AlbumPhotoForm.edit(PetDocument this.existing, {super.key})
    : petId = existing.petId,
      picked = null;

  final String petId;

  /// A new one, not sent yet.
  final PickedPhoto? picked;
  final PetDocument? existing;

  @override
  ConsumerState<AlbumPhotoForm> createState() => _AlbumPhotoFormState();
}

class _AlbumPhotoFormState extends ConsumerState<AlbumPhotoForm> {
  late final _caption = TextEditingController(text: widget.existing?.caption);
  late DateTime _takenOn = widget.picked?.takenOn ?? widget.existing!.takenOn!;

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  Future<void> _save(ProviderContainer container) async {
    final typed = _caption.text.trim();
    final caption = typed.isEmpty ? null : typed;
    final repository = container.read(documentsRepositoryProvider);
    await switch (widget.picked) {
      (:final file, takenOn: _) => repository.add(
        file.named(PetDocument.nameOfPhoto(_takenOn, caption: caption)),
        petId: widget.petId,
        takenOn: _takenOn,
      ),
      null => repository.describe(widget.existing!, takenOn: _takenOn, caption: caption),
    };
    container.invalidate(documentsProvider(widget.petId));
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    final today = DateTime.now();
    return AppFormSheet(
      title: existing == null ? 'Nouvelle photo' : 'Modifier la photo',
      petId: widget.petId,
      validate: () => null,
      onSave: _save,
      fields: [
        Center(
          child: Image(
            image: ResizeImage(
              switch (widget.picked) {
                (:final file, takenOn: _) => MemoryImage(file.bytes),
                null => DocumentImage(
                  existing!.path,
                  ref.watch(documentsRepositoryProvider).download,
                ),
              },
              width: 900,
            ),
            height: 200,
            // Its own corners, whatever its shape. The room is there before it is.
            frameBuilder: (_, photo, frame, _) => frame == null
                ? const SizedBox(height: 200)
                : ClipRRect(borderRadius: BorderRadius.circular(14), child: photo),
            excludeFromSemantics: true,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
        ),
        DateField(
          label: 'Prise le',
          date: _takenOn,
          firstDate: DateTime(firstPhotoYear),
          lastDate: _takenOn.isAfter(today) ? _takenOn : today,
          onChanged: (date) => setState(() => _takenOn = date),
        ),
        LabeledField(
          label: 'Légende',
          isOptional: true,
          child: TextField(
            controller: _caption,
            decoration: const InputDecoration(hintText: 'Premier bain de mer'),
            textCapitalization: TextCapitalization.sentences,
            maxLength: 80,
          ),
        ),
      ],
    );
  }
}
