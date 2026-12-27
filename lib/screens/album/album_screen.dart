import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../album.dart';
import '../../formatting.dart';
import '../../models/pet.dart';
import '../../models/pet_document.dart';
import '../../pet_year.dart';
import '../../providers/clock_provider.dart';
import '../../providers/documents_provider.dart';
import '../../providers/pets_provider.dart';
import '../../widgets/async_body.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/line_end.dart';
import '../../widgets/peek.dart';
import '../../widgets/record_tile.dart';
import '../records/records_scaffold.dart';
import 'album_actions.dart';
import 'album_photo_form.dart';
import 'album_photo_page.dart';
import 'album_thumbnail.dart';

/// A pet's photos over the years, by month, with how old it was.
class AlbumScreen extends ConsumerWidget {
  const AlbumScreen({required this.petId, super.key});

  final String petId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pet = ref.watch(petsProvider).value?.where((pet) => pet.id == petId).firstOrNull;
    return RecordsScaffold(
      title: 'Album',
      petId: petId,
      onAdd: () => addToAlbum(context, petId),
      body: AsyncBody(
        value: ref.watch(documentsProvider(petId)).whenData(albumIn),
        onRetry: () => ref.invalidate(documentsProvider(petId)),
        empty: EmptyState(
          illustration: const Icon(Icons.photo_library_outlined, size: 64),
          title: 'Aucune photo',
          subtitle: pet?.isInMemory ?? false
              ? 'Rassemble ici ses photos : elles se rangent toutes seules, par date.'
              : 'Ajoute une photo de temps en temps, et tu verras comme il change. Les plus '
                    'anciennes se rangent toutes seules, par date.',
        ),
        builder: (album) => _Album(album, pet: pet),
      ),
    );
  }
}

class _Album extends ConsumerWidget {
  const _Album(this.album, {required this.pet});

  /// The latest first.
  final List<PetDocument> album;

  /// Null while it loads.
  final Pet? pet;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pet = this.pet;
    final text = Theme.of(context).textTheme;
    final year = yearToTell({
      for (final photo in album) photo.takenOn!.year,
    }, now: ref.watch(clockProvider)());
    final byMonth = <String, List<PetDocument>>{};
    for (final photo in album) {
      byMonth.putIfAbsent(capitalized(monthLabel(photo.takenOn!)), () => []).add(photo);
    }
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
          sliver: SliverList.list(
            children: [
              if (thenAndNow(album) case (:final then, :final now)) ...[
                _ThenAndNow(then: then, now: now, pet: pet),
                const SizedBox(height: 12),
              ],
              if (pet != null)
                TileCard(
                  tiles: [
                    ListTile(
                      leading: const Icon(Icons.auto_awesome_outlined),
                      title: Text('${pet.name} en $year'),
                      subtitle: const Text('Son année en une image, à partager'),
                      trailing: const LineEnd.page(),
                      onTap: () => context.push('/pets/${pet.id}/annee?de=$year'),
                    ),
                  ],
                ),
            ],
          ),
        ),
        for (final MapEntry(key: month, value: photos) in byMonth.entries) ...[
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
            sliver: SliverToBoxAdapter(
              child: Semantics(
                header: true,
                child: Text.rich(
                  TextSpan(
                    text: month,
                    style: text.titleMedium,
                    children: [
                      if (pet == null ? null : ageOn(photos.first.takenOn!, pet) case final age?)
                        TextSpan(text: '  ·  $age', style: text.bodySmall),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 140,
                mainAxisSpacing: 6,
                crossAxisSpacing: 6,
              ),
              itemCount: photos.length,
              itemBuilder: (context, index) => _Photo(photos[index], key: ValueKey(photos[index].id)),
            ),
          ),
        ],
        const SliverPadding(padding: EdgeInsets.only(bottom: 28)),
      ],
    );
  }
}

class _Photo extends StatelessWidget {
  const _Photo(this.photo, {super.key});

  final PetDocument photo;

  @override
  Widget build(BuildContext context) => Peekable(
    peek: () => Peek(
      title: photo.name,
      picture: AlbumThumbnail(photo, size: 280),
      actions: albumActions(context, photo),
    ),
    child: AlbumThumbnail(photo, onTap: () => openAlbumPhoto(context, photo)),
  );
}

/// How far it has come: the first photo next to the last.
class _ThenAndNow extends StatelessWidget {
  const _ThenAndNow({required this.then, required this.now, required this.pet});

  final PetDocument then;
  final PetDocument now;
  final Pet? pet;

  @override
  Widget build(BuildContext context) {
    final pet = this.pet;
    final text = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            for (final photo in [then, now])
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AspectRatio(
                      aspectRatio: 1,
                      child: AlbumThumbnail(photo, onTap: () => openAlbumPhoto(context, photo)),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      (pet == null ? null : ageOn(photo.takenOn!, pet)) ??
                          '${photo.takenOn!.year}',
                      style: text.titleSmall,
                    ),
                    Text(shortDate(photo.takenOn!), style: text.bodySmall),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
