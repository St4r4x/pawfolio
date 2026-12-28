import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../album.dart';
import '../../error_message.dart';
import '../../models/pet.dart';
import '../../models/pet_document.dart';
import '../../pet_year.dart';
import '../../providers/clock_provider.dart';
import '../../providers/documents_provider.dart';
import '../../providers/pet_records_provider.dart';
import '../../providers/pets_provider.dart';
import '../../providers/picture_sharer_provider.dart';
import '../../widgets/add_bar.dart';
import '../../widgets/choice_chips.dart';
import '../../widgets/document_image.dart';
import '../../widgets/inline_error.dart';
import '../../widgets/load_error.dart';
import '../../widgets/record_tile.dart';
import '../../widgets/section_title.dart';
import '../../widgets/skeleton.dart';
import '../album/album_photo_form.dart';
import '../album/album_thumbnail.dart';
import '../records/records_scaffold.dart';
import 'year_picture.dart';

/// A pet's year as a picture, to send to the family: which year, which photos, and off it
/// goes.
class YearScreen extends ConsumerStatefulWidget {
  const YearScreen({required this.petId, this.year, super.key});

  final String petId;

  /// The one to start with. Null for the last one there is something to tell about.
  final int? year;

  @override
  ConsumerState<YearScreen> createState() => _YearScreenState();
}

class _YearScreenState extends ConsumerState<YearScreen> {
  final _pictureKey = GlobalKey();
  late int? _year = widget.year;

  /// The photos that were ticked, by their id, the first one first. Null leaves the choice to
  /// the app.
  List<String>? _chosen;

  /// Those that can't be loaded: the picture would have a hole.
  final _missing = <ImageProvider>{};
  bool _busy = false;
  String? _error;

  ImageProvider _imageOf(PetDocument photo) =>
      DocumentImage(photo.path, ref.read(documentsRepositoryProvider).download);

  /// The photos of [year] to show, in the order they were taken.
  List<PetDocument> _photosOf(PetYear year) {
    final chosen = [
      for (final photo in year.photos)
        if (_chosen?.contains(photo.id) ?? false) photo,
    ];
    return (chosen.isEmpty ? spreadOver(year.photos, YearPicture.mostPhotos) : chosen).reversed
        .toList();
  }

  List<PictureOfYear> _picturesOf(PetYear year) {
    final photos = _photosOf(year);
    if (photos.isNotEmpty) {
      return [for (final photo in photos) (photo: _imageOf(photo), takenOn: photo.takenOn)];
    }
    return [
      if (year.pet.photoUrl case final url?) (photo: NetworkImage(url), takenOn: null),
    ];
  }

  void _toggle(PetDocument photo, PetYear year) {
    final chosen = [
      ...(_chosen ?? [for (final photo in _photosOf(year)) photo.id]),
    ];
    if (!chosen.remove(photo.id)) chosen.add(photo.id);
    setState(() {
      _error = null;
      // At least one, and no more than there is room for: the first one ticked makes way.
      _chosen = chosen.isEmpty
          ? [photo.id]
          : chosen.sublist(
              chosen.length > YearPicture.mostPhotos ? chosen.length - YearPicture.mostPhotos : 0,
            );
    });
  }

  Future<void> _share(PetYear year) async {
    final share = ref.read(pictureSharerProvider);
    setState(() {
      _busy = true;
      _error = null;
      _missing.clear();
    });
    try {
      await Future.wait([
        for (final (:photo, takenOn: _) in _picturesOf(year))
          precacheImage(photo, context, onError: (_, _) => _missing.add(photo)),
      ]);
      if (_missing.isNotEmpty) {
        // Not without a word: it is for its photos.
        if (mounted) {
          setState(() => _error = "Une photo ne s'est pas chargée. Réessaie, ou choisis-en une autre.");
        }
        return;
      }
      final png = await pictureOf(_pictureKey);
      if (png != null) await share(png, year.title);
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final petId = widget.petId;
    final now = ref.watch(clockProvider)();
    final pet = ref.watch(petsProvider).value?.where((pet) => pet.id == petId).firstOrNull;
    final loaded = ref.watch(petRecordsProvider(petId));
    final records = loaded.value;
    if (pet == null || records == null) {
      return RecordsScaffold(
        title: 'Son année',
        petId: petId,
        bottomBar: const SizedBox.shrink(),
        body: loaded.hasError && !loaded.hasValue
            ? LoadError(error: loaded.error!, onRetry: () => refreshPetRecords(ref, petId))
            : const SkeletonPage(),
      );
    }
    final told = yearsToTell(records, now: now);
    final years = told.isEmpty ? [now.year] : told;
    final year = PetYear.of(
      pet,
      records,
      years.contains(_year) ? _year! : yearToTell(years, now: now),
      now: now,
    );
    return RecordsScaffold(
      title: 'Son année',
      petId: petId,
      bottomBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_error case final error?) InlineError(error),
          AddBar(
            onPressed: _busy ? null : () => _share(year),
            icon: Icons.ios_share,
            label: _busy ? 'Un instant…' : "Partager l'image",
          ),
        ],
      ),
      // Not a lazy list: the picture has to be drawn to be shared, even out of sight.
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (years.length > 1) ...[
              ChoiceChips(
                options: {for (final year in years) year: '$year'},
                value: year.year,
                onChanged: (year) => setState(() {
                  _year = year;
                  _chosen = null;
                  _error = null;
                }),
              ),
              const SizedBox(height: 12),
            ],
            Semantics(
              label: [
                "Aperçu de l'image",
                year.title,
                for (final (value, label) in year.facts) '$value $label',
              ].join(', '),
              image: true,
              excludeSemantics: true,
              child: Card(
                margin: EdgeInsets.zero,
                clipBehavior: Clip.antiAlias,
                child: FittedBox(
                  child: RepaintBoundary(
                    key: _pictureKey,
                    child: YearPicture(year, photos: _picturesOf(year)),
                  ),
                ),
              ),
            ),
            ..._choices(pet, year),
          ],
        ),
      ),
    );
  }

  List<Widget> _choices(Pet pet, PetYear year) {
    final shown = {for (final photo in _photosOf(year)) photo.id};
    if (year.photos.length < 2) {
      return [
        const SizedBox(height: 20),
        TileCard(
          tiles: [
            ListTile(
              leading: const Icon(Icons.add_a_photo_outlined),
              title: Text('Ajoute des photos de ${year.year}'),
              subtitle: const Text('Elles vont dans son album, et sur cette image.'),
              onTap: () => addToAlbum(context, pet.id),
            ),
          ],
        ),
      ];
    }
    return [
      SectionTitle('Ses photos de ${year.year}'),
      Text("Touche celles que tu veux sur l'image, ${YearPicture.mostPhotos} au plus."),
      const SizedBox(height: 12),
      GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 110,
          mainAxisSpacing: 6,
          crossAxisSpacing: 6,
        ),
        itemCount: year.photos.length,
        itemBuilder: (_, index) {
          final photo = year.photos[index];
          return AlbumThumbnail(
            photo,
            isChosen: shown.contains(photo.id),
            onTap: () => _toggle(photo, year),
          );
        },
      ),
    ];
  }
}
