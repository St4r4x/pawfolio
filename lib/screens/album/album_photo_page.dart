import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../album.dart';
import '../../formatting.dart';
import '../../models/pet_document.dart';
import '../../providers/documents_provider.dart';
import '../../providers/pets_provider.dart';
import '../../widgets/document_tile.dart';
import '../../widgets/quick_action.dart';
import 'album_actions.dart';

/// Shows [photo] on the whole screen, with the others of its album on either side.
Future<void> openAlbumPhoto(BuildContext context, PetDocument photo) =>
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(builder: (_) => AlbumPhotoPage(photo)),
    );

class AlbumPhotoPage extends ConsumerStatefulWidget {
  const AlbumPhotoPage(this.photo, {super.key});

  /// The first one to show.
  final PetDocument photo;

  @override
  ConsumerState<AlbumPhotoPage> createState() => _AlbumPhotoPageState();
}

class _AlbumPhotoPageState extends ConsumerState<AlbumPhotoPage> {
  late int _index = _album.indexWhere((photo) => photo.id == widget.photo.id);
  late final _pages = PageController(initialPage: _index);

  /// A finger then moves the photo, not the album.
  bool _isZoomed = false;

  List<PetDocument> get _album =>
      albumIn(ref.read(documentsProvider(widget.photo.petId)).value ?? [widget.photo]);

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final petId = widget.photo.petId;
    ref.listen(documentsProvider(petId), (previous, next) {
      if (next.isLoading || !next.hasValue) return;
      final shown = albumIn(previous?.value ?? const []).elementAtOrNull(_index);
      final album = albumIn(next.requireValue);
      if (album.isEmpty) {
        Navigator.of(context).pop();
        return;
      }
      // With another date, it moves in the album: the page follows it.
      final index = album.indexWhere((photo) => photo.id == shown?.id);
      final now = index < 0 ? _index.clamp(0, album.length - 1) : index;
      setState(() {
        // Deleted while it was looked at closer.
        if (index < 0) _isZoomed = false;
        _index = now;
      });
      if (now != _pages.page?.round()) _pages.jumpToPage(now);
    });
    final album = albumIn(ref.watch(documentsProvider(petId)).value ?? [widget.photo]);
    final photo = album.elementAtOrNull(_index) ?? album.lastOrNull ?? widget.photo;
    final pet = ref.watch(petsProvider).value?.where((pet) => pet.id == petId).firstOrNull;
    final text = Theme.of(context).textTheme;
    final [share, ...others] = albumActions(context, photo);
    return Scaffold(
      appBar: AppBar(
        title: Text('${_index + 1} sur ${album.length}'),
        actions: [
          IconButton(icon: Icon(share.icon), tooltip: share.label, onPressed: share.run),
          PopupMenuButton<QuickAction>(
            tooltip: "Plus d'actions",
            onSelected: (action) => action.run(),
            itemBuilder: (_) => [
              for (final action in others) PopupMenuItem(value: action, child: Text(action.label)),
            ],
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: PageView.builder(
                controller: _pages,
                physics: _isZoomed ? const NeverScrollableScrollPhysics() : null,
                onPageChanged: (index) => setState(() => _index = index),
                itemCount: album.length,
                itemBuilder: (_, index) => _Zoomable(
                  key: ValueKey(album[index].id),
                  onZoomed: (zoomed) => setState(() => _isZoomed = zoomed),
                  child: DocumentPhoto(album[index]),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
              child: Column(
                children: [
                  if (photo.caption case final caption?)
                    Text(caption, style: text.titleMedium, textAlign: TextAlign.center),
                  Text(
                    [
                      fullDate(photo.takenOn!),
                      ?(pet == null ? null : ageOn(photo.takenOn!, pet)),
                    ].join(' · '),
                    style: text.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Can be looked at closer, and says when it is.
class _Zoomable extends StatefulWidget {
  const _Zoomable({required this.onZoomed, required this.child, super.key});

  final ValueChanged<bool> onZoomed;
  final Widget child;

  @override
  State<_Zoomable> createState() => _ZoomableState();
}

class _ZoomableState extends State<_Zoomable> {
  final _view = TransformationController();
  bool _isZoomed = false;

  @override
  void initState() {
    super.initState();
    _view.addListener(() {
      final zoomed = _view.value.getMaxScaleOnAxis() > 1.01;
      if (zoomed != _isZoomed) widget.onZoomed(_isZoomed = zoomed);
    });
  }

  @override
  void dispose() {
    _view.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => InteractiveViewer(
    transformationController: _view,
    maxScale: 6,
    child: SizedBox.expand(child: widget.child),
  );
}
