import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../documents.dart';
import '../error_message.dart';
import '../models/pet_document.dart';
import '../providers/documents_provider.dart';
import 'document_image.dart';
import 'share_document_button.dart';
import 'video_page.dart';
import 'video_stage.dart';

/// One file: a photo, a video or a PDF.
class DocumentTile extends StatelessWidget {
  const DocumentTile({
    required this.kind,
    required this.name,
    required this.onRemove,
    this.preview,
    this.details,
    this.onTap,
    this.onRename,
    this.onShare,
    super.key,
  });

  final DocumentKind kind;

  /// What to show in place of the usual icon, such as a photo in small.
  final Widget? preview;
  final String name;
  final String? details;
  final VoidCallback? onTap;
  final VoidCallback onRemove;

  /// When set, a menu offers to share, rename or remove, instead of a bin.
  final VoidCallback? onRename;
  final VoidCallback? onShare;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: details == null ? EdgeInsets.zero : const EdgeInsets.only(left: 16, right: 4),
      leading: preview ?? _DocumentIcon(kind),
      title: Text(name, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: details == null ? null : Text(details!),
      trailing: switch (onRename) {
        final onRename? => PopupMenuButton<VoidCallback>(
          icon: Icon(Icons.more_vert, size: 20, color: colors.onSurfaceVariant),
          tooltip: 'Options de $name',
          onSelected: (action) => action(),
          itemBuilder: (_) => [
            if (onShare case final onShare?)
              PopupMenuItem(value: onShare, child: const Text('Partager')),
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
  const _DocumentIcon(this.kind, {this.size = 40});

  final DocumentKind kind;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: colors.surfaceContainerHighest,
      foregroundColor: colors.onSurface,
      child: Icon(switch (kind) {
        DocumentKind.photo => Icons.image_outlined,
        DocumentKind.video => Icons.videocam_outlined,
        DocumentKind.pdf => Icons.picture_as_pdf_outlined,
      }, size: 20),
    );
  }
}

/// A photo or a video in small, or the usual icon until it is there. Always the icon for a PDF.
class DocumentPreview extends ConsumerWidget {
  const DocumentPreview(this.document, {this.size = 40, super.key});

  final PetDocument document;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final icon = _DocumentIcon(document.kind, size: size);
    final path = document.picture;
    if (path == null) return icon;
    final width = (size * 2 * MediaQuery.devicePixelRatioOf(context)).round();
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Image(
        // Photos are large enough to read small print: kept whole, a few of them would
        // fill the memory.
        image: ResizeImage(
          DocumentImage(path, ref.watch(documentsRepositoryProvider).download),
          width: width,
        ),
        width: size,
        height: size,
        fit: BoxFit.cover,
        frameBuilder: (_, picture, frame, _) => switch (document.kind) {
          _ when frame == null => icon,
          DocumentKind.video => Stack(
            alignment: Alignment.center,
            children: [picture, PlayMark(size: size.clamp(28, 64) * 0.7)],
          ),
          _ => picture,
        },
        errorBuilder: (_, _, _) => icon,
      ),
    );
  }
}

/// Asks where a new document comes from. Always a photo, unless it can also be a video or a
/// PDF.
Future<DocumentOrigin?> showDocumentOriginSheet(
  BuildContext context, {
  bool orPdf = true,
  bool orVideo = false,
}) => showModalBottomSheet<DocumentOrigin>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (sheetContext) => SafeArea(
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (origin, icon, label) in [
            (DocumentOrigin.camera, Icons.camera_alt_outlined, 'Prendre une photo'),
            if (orVideo) (DocumentOrigin.film, Icons.videocam_outlined, 'Filmer'),
            (DocumentOrigin.gallery, Icons.photo_library_outlined, 'Choisir des photos'),
            if (orVideo) (DocumentOrigin.video, Icons.video_library_outlined, 'Choisir une vidéo'),
            if (orPdf) (DocumentOrigin.pdf, Icons.picture_as_pdf_outlined, 'Choisir un PDF'),
          ])
            ListTile(
              leading: Icon(icon),
              title: Text(label),
              onTap: () => Navigator.of(sheetContext).pop(origin),
            ),
        ],
      ),
    ),
  ),
);

/// Shows a photo or a video in the app, and hands a PDF to the phone's own reader.
Future<void> openDocument(BuildContext context, PetDocument document) async {
  if (document.kind == DocumentKind.pdf) {
    return ProviderScope.containerOf(context, listen: false).read(pdfOpenerProvider)(document);
  }
  final page = document.kind == DocumentKind.video ? VideoPage(document) : _PhotoPage(document);
  // Not awaited: the document is open, whenever it gets closed.
  Navigator.of(context, rootNavigator: true)
      .push(MaterialPageRoute<void>(builder: (_) => page));
}

/// A photo, which can be zoomed in to read the small print.
class _PhotoPage extends StatelessWidget {
  const _PhotoPage(this.document);

  final PetDocument document;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(document.name),
      actions: [ShareDocumentButton(document), const SizedBox(width: 8)],
    ),
    body: SizedBox.expand(
      child: InteractiveViewer(maxScale: 6, child: DocumentPhoto(document)),
    ),
  );
}

/// A photo in full, with what went wrong when it can't be shown.
class DocumentPhoto extends ConsumerWidget {
  const DocumentPhoto(this.document, {super.key});

  final PetDocument document;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Image(
    image: DocumentImage(document.path, ref.watch(documentsRepositoryProvider).download),
    semanticLabel: document.name,
    frameBuilder: (_, photo, frame, _) =>
        frame == null ? const Center(child: CircularProgressIndicator()) : photo,
    errorBuilder: (_, error, _) => Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(errorMessage(error), textAlign: TextAlign.center),
      ),
    ),
  );
}
