import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/pet_document.dart';
import '../../providers/documents_provider.dart';
import '../../widgets/document_image.dart';

/// A photo of the album in small, cut to a square.
class AlbumThumbnail extends ConsumerWidget {
  const AlbumThumbnail(this.photo, {this.size, this.onTap, this.isChosen, super.key});

  final PetDocument photo;

  /// How wide and tall. Null for all the room there is.
  final double? size;
  final VoidCallback? onTap;

  /// Whether it is among those that were ticked, where they can be.
  final bool? isChosen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final empty = ColoredBox(
      color: colors.surfaceContainerHighest,
      child: Icon(Icons.image_outlined, color: colors.onSurfaceVariant),
    );
    final download = ref.watch(documentsRepositoryProvider).download;
    return Semantics(
      label: photo.name,
      image: true,
      button: onTap != null,
      selected: isChosen,
      child: SizedBox.square(
        dimension: size,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Stack(
            fit: StackFit.expand,
            children: [
              LayoutBuilder(
                builder: (context, constraints) => Image(
                  // Kept whole, a page of them would fill the memory. Its shorter side still
                  // has to fill the square.
                  image: ResizeImage(
                    DocumentImage(photo.path, download),
                    width:
                        (max(1, constraints.maxWidth) *
                                1.5 *
                                MediaQuery.devicePixelRatioOf(context))
                            .round(),
                  ),
                  fit: BoxFit.cover,
                  // Faces are rarely at the bottom.
                  alignment: const Alignment(0, -0.4),
                  excludeFromSemantics: true,
                  frameBuilder: (_, photo, frame, _) => frame == null ? empty : photo,
                  errorBuilder: (_, _, _) => empty,
                ),
              ),
              if (isChosen ?? false)
                DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(color: colors.primary, width: 3),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Align(
                    alignment: Alignment.topRight,
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: CircleAvatar(
                        radius: 11,
                        backgroundColor: colors.primary,
                        foregroundColor: colors.onPrimary,
                        child: const Icon(Icons.check, size: 16),
                      ),
                    ),
                  ),
                ),
              // Above the photo, for the ripple to show.
              if (onTap != null)
                Material(type: MaterialType.transparency, child: InkWell(onTap: onTap)),
            ],
          ),
        ),
      ),
    );
  }
}
