import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../error_message.dart';
import '../models/pet_document.dart';
import '../providers/documents_provider.dart';
import '../providers/link_opener_provider.dart';

/// One file: a photo or a PDF.
class DocumentTile extends StatelessWidget {
  const DocumentTile({
    required this.isImage,
    required this.name,
    required this.onRemove,
    this.photoPath,
    this.details,
    this.onTap,
    this.onRename,
    super.key,
  });

  final bool isImage;

  /// Where a photo already sent is, to show it in small.
  final String? photoPath;
  final String name;
  final String? details;
  final VoidCallback? onTap;
  final VoidCallback onRemove;

  /// When set, a menu offers to rename or remove, instead of a bin.
  final VoidCallback? onRename;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: details == null ? EdgeInsets.zero : const EdgeInsets.only(left: 16, right: 4),
      leading: photoPath == null ? _DocumentIcon(isImage: isImage) : _Preview(photoPath!),
      title: Text(name, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: details == null ? null : Text(details!),
      trailing: switch (onRename) {
        final onRename? => PopupMenuButton<VoidCallback>(
          icon: Icon(Icons.more_vert, size: 20, color: colors.onSurfaceVariant),
          tooltip: 'Options de $name',
          onSelected: (action) => action(),
          itemBuilder: (_) => [
            PopupMenuItem(value: onRename, child: const Text('Renommer')),
            PopupMenuItem(value: onRemove, child: const Text('Supprimer')),
          ],
        ),
        null => IconButton(
          icon: Icon(Icons.delete_outline, size: 20, color: colors.onSurfaceVariant),
          tooltip: 'Supprimer $name',
          onPressed: onRemove,
        ),
      },
      onTap: onTap,
    );
  }
}

class _DocumentIcon extends StatelessWidget {
  const _DocumentIcon({required this.isImage});

  final bool isImage;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return CircleAvatar(
      backgroundColor: colors.surfaceContainerHighest,
      foregroundColor: colors.onSurface,
      child: Icon(isImage ? Icons.image_outlined : Icons.picture_as_pdf_outlined, size: 20),
    );
  }
}

/// A photo in small, or the usual icon until it is there.
class _Preview extends ConsumerWidget {
  const _Preview(this.path);

  final String path;

  static const _size = 40.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const icon = _DocumentIcon(isImage: true);
    final link = ref.watch(documentPreviewProvider(path)).value;
    if (link == null) return icon;
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Image.network(
        '$link',
        width: _size,
        height: _size,
        fit: BoxFit.cover,
        // Photos are large enough to read small print: kept whole, a few of them would
        // fill the memory.
        cacheWidth: (_size * 2 * MediaQuery.devicePixelRatioOf(context)).round(),
        frameBuilder: (_, photo, frame, _) => frame == null ? icon : photo,
        errorBuilder: (_, _, _) => icon,
      ),
    );
  }
}

/// Asks where a new document comes from.
Future<DocumentOrigin?> showDocumentOriginSheet(BuildContext context) =>
    showModalBottomSheet<DocumentOrigin>(
      context: context,
      useRootNavigator: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (origin, icon, label) in [
              (DocumentOrigin.camera, Icons.camera_alt_outlined, 'Prendre une photo'),
              (DocumentOrigin.gallery, Icons.photo_library_outlined, 'Choisir des photos'),
              (DocumentOrigin.pdf, Icons.picture_as_pdf_outlined, 'Choisir un PDF'),
            ])
              ListTile(
                leading: Icon(icon),
                title: Text(label),
                onTap: () => Navigator.of(sheetContext).pop(origin),
              ),
          ],
        ),
      ),
    );

/// Shows a photo in the app, and hands a PDF to the phone's own reader.
Future<void> openDocument(BuildContext context, PetDocument document) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final navigator = Navigator.of(context, rootNavigator: true);
  final link = await container.read(documentsRepositoryProvider).link(document.path);
  if (!document.isImage) return container.read(linkOpenerProvider)(link);
  if (!navigator.mounted) return;
  // Not awaited: the document is open, whenever it gets closed.
  navigator.push(
    MaterialPageRoute<void>(builder: (_) => _PhotoPage(name: document.name, link: link)),
  );
}

/// A photo, which can be zoomed in to read the small print.
class _PhotoPage extends StatelessWidget {
  const _PhotoPage({required this.name, required this.link});

  final String name;
  final Uri link;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(name)),
    body: SizedBox.expand(
      child: InteractiveViewer(
        maxScale: 6,
        child: Image.network(
          '$link',
          semanticLabel: name,
          loadingBuilder: (_, child, progress) =>
              progress == null ? child : const Center(child: CircularProgressIndicator()),
          errorBuilder: (_, error, _) => Center(child: Text(errorMessage(error))),
        ),
      ),
    ),
  );
}
