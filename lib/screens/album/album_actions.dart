import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../error_message.dart';
import '../../models/pet_document.dart';
import '../../providers/documents_provider.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/quick_action.dart';
import 'album_photo_form.dart';

/// What can be done with a [photo] of the album, wherever it is shown.
List<QuickAction> albumActions(BuildContext context, PetDocument photo) => [
  QuickAction(Icons.ios_share, 'Partager', () => _share(context, photo)),
  QuickAction(
    Icons.edit_outlined,
    'Modifier',
    () => showFormSheet(context, AlbumPhotoForm.edit(photo)),
  ),
  QuickAction(
    Icons.delete_outline,
    'Supprimer',
    () => _delete(context, photo),
    destructive: true,
  ),
];

/// Runs [action], and says what went wrong at the bottom of the page, even once it is closed.
Future<void> _attempt(
  BuildContext context,
  Future<void> Function(ProviderContainer container) action,
) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await action(ProviderScope.containerOf(context, listen: false));
  } catch (error) {
    messenger.showSnackBar(SnackBar(content: Text(errorMessage(error))));
  }
}

Future<void> _share(BuildContext context, PetDocument photo) =>
    _attempt(context, (container) => container.read(documentSharerProvider)(photo));

Future<void> _delete(BuildContext context, PetDocument photo) async {
  final confirmed = await confirm(
    context,
    title: 'Supprimer cette photo ?',
    message: "Elle sera supprimée définitivement de l'album.",
  );
  if (!confirmed || !context.mounted) return;
  await _attempt(context, (container) async {
    await container.read(documentsRepositoryProvider).delete(photo);
    container.invalidate(documentsProvider(photo.petId));
  });
}
