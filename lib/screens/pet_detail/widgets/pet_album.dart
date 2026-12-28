import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../album.dart';
import '../../../models/pet.dart';
import '../../../providers/pet_records_provider.dart';
import '../../../widgets/line_end.dart';
import '../../../widgets/record_tile.dart';
import '../../../widgets/section_title.dart';
import '../../album/album_photo_page.dart';
import '../../album/album_thumbnail.dart';

/// The last photos of a pet's album, on its page.
class PetAlbum extends StatelessWidget {
  const PetAlbum({required this.pet, required this.records, super.key});

  final Pet pet;
  final PetRecords records;

  static const _shown = 4;

  @override
  Widget build(BuildContext context) {
    final album = albumIn(records.documents);
    void open() => context.push('/pets/${pet.id}/album');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          'Album',
          action: album.isEmpty
              ? null
              : TextButton(onPressed: open, child: const Text('Tout voir')),
        ),
        if (album.isEmpty)
          TileCard(
            tiles: [
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: Text(pet.isInMemory ? 'Ses photos' : 'Une photo de temps en temps'),
                subtitle: Text(
                  pet.isInMemory
                      ? 'Rassemblées ici, par date.'
                      : 'Pour le voir changer, et partager son année.',
                ),
                trailing: const LineEnd.page(),
                onTap: open,
              ),
            ],
          )
        else
          Row(
            spacing: 6,
            children: [
              for (var i = 0; i < _shown; i++)
                Expanded(
                  child: i < album.length
                      ? AspectRatio(
                          aspectRatio: 1,
                          child: AlbumThumbnail(
                            album[i],
                            onTap: () => openAlbumPhoto(context, album[i]),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
            ],
          ),
      ],
    );
  }
}
