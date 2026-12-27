import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../error_message.dart';
import '../../lost_pet.dart';
import '../../models/pet.dart';
import '../../providers/clock_provider.dart';
import '../../providers/link_opener_provider.dart';
import '../../providers/pets_provider.dart';
import '../../providers/poster_sharer_provider.dart';
import '../../widgets/add_bar.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/date_field.dart';
import '../../widgets/inline_error.dart';
import '../../widgets/labeled_field.dart';
import '../../widgets/line_end.dart';
import '../../widgets/notes_field.dart';
import '../../widgets/record_tile.dart';
import '../home/widgets/pet_form.dart';
import 'lost_poster.dart';

/// The first things to do when a pet has run away: a poster to send around, then whom to
/// tell.
class LostPetScreen extends ConsumerWidget {
  const LostPetScreen({required this.petId, super.key});

  final String petId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pets = ref.watch(petsProvider).value;
    final pet = pets?.where((pet) => pet.id == petId).firstOrNull;
    return pet == null
        ? Scaffold(
            appBar: AppBar(title: const Text('Il est perdu')),
            body: Center(
              child: pets == null
                  ? const CircularProgressIndicator()
                  : const Text("Cet animal n'est plus là."),
            ),
          )
        : _LostPet(pet: pet, pets: pets!);
  }
}

class _LostPet extends ConsumerStatefulWidget {
  const _LostPet({required this.pet, required this.pets});

  final Pet pet;
  final List<Pet> pets;

  @override
  ConsumerState<_LostPet> createState() => _LostPetState();
}

class _LostPetState extends ConsumerState<_LostPet> {
  final _posterKey = GlobalKey();
  final _place = TextEditingController();
  final _signs = TextEditingController();

  /// Whom the pet's sitter has to call: often the right person here too.
  late final _phone = TextEditingController(
    text: [
      widget.pet,
      ...widget.pets,
    ].map((pet) => phoneIn(pet.care.contact)).nonNulls.firstOrNull,
  );
  late DateTime _since = ref.read(clockProvider)();

  /// Null without one, or when it can't be loaded.
  ImageProvider? _photo;

  /// Once the photo is on the poster, or will never be.
  Future<void> _photoReady = Future.value();
  bool _photoFailed = false;
  bool _busy = false;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadPhoto();
  }

  @override
  void didUpdateWidget(_LostPet old) {
    super.didUpdateWidget(old);
    if (widget.pet.photoUrl != old.pet.photoUrl) _loadPhoto();
  }

  void _loadPhoto() {
    final url = widget.pet.photoUrl;
    final photo = url == null ? null : NetworkImage(url);
    if (photo == _photo) return;
    _photo = photo;
    _photoFailed = false;
    if (photo == null) return;
    _photoReady = precacheImage(
      photo,
      context,
      onError: (error, _) {
        debugPrint('Could not load the photo: $error');
        if (!mounted) return;
        setState(() {
          _photo = null;
          _photoFailed = true;
        });
      },
    );
  }

  Future<void> _retryPhoto() async {
    // One that arrived but can't be read stays in memory, and would fail again at once.
    await NetworkImage(widget.pet.photoUrl!).evict();
    if (mounted) setState(_loadPhoto);
  }

  @override
  void dispose() {
    _place.dispose();
    _signs.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _share() async {
    FocusScope.of(context).unfocus();
    if (_phone.text.trim().isEmpty) {
      setState(() => _error = 'Indique le numéro à appeler.');
      return;
    }
    setState(() {
      _error = null;
      _busy = true;
    });
    final share = ref.read(posterSharerProvider);
    final awaited = _photo;
    try {
      await _photoReady;
      // Not without a word: a poster is hardly worth it without the photo.
      if (awaited != null && _photo == null) {
        if (mounted) {
          setState(
            () => _error = "Sa photo ne s'est pas chargée. Réessaie, ou partage sans elle.",
          );
        }
        return;
      }
      // With the last letters typed.
      await WidgetsBinding.instance.endOfFrame;
      final poster = _posterKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (poster == null) return;
      // Enough to be printed, and light enough to be sent.
      final image = await poster.toImage(pixelRatio: 2);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      await share(png!.buffer.asUint8List(), widget.pet.name);
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(
    String label,
    TextEditingController controller,
    String hint, {
    TextInputType? keyboardType,
    int maxLines = 1,
    bool isOptional = false,
  }) => LabeledField(
    label: label,
    isOptional: isOptional,
    child: TextField(
      controller: controller,
      keyboardType: keyboardType,
      minLines: 1,
      maxLines: maxLines,
      textCapitalization: TextCapitalization.sentences,
      decoration: InputDecoration(hintText: hint),
      onChanged: (_) => setState(() {}),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pet = widget.pet;
    final now = ref.watch(clockProvider)();
    return Scaffold(
      appBar: AppBar(title: Text(lostLabel(pet))),
      // Not a lazy list: the poster has to be drawn to be shared, even out of sight.
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 18,
          children: [
            const Text(
              "Complète l'affiche, puis partage-la : messages, réseaux, commerçants du quartier.",
            ),
            _field(
              'Numéro à appeler',
              _phone,
              '06 12 34 56 78',
              keyboardType: TextInputType.phone,
            ),
            DateField(
              label: 'Perdu le',
              date: _since,
              lastDate: now,
              onChanged: (date) => setState(() => _since = date),
            ),
            _field(
              'Vu pour la dernière fois',
              _place,
              'Parc, rue, ville',
              isOptional: true,
            ),
            _field(
              'Pour le reconnaître',
              _signs,
              'Collier rouge, tache blanche, craintif',
              maxLines: 3,
              isOptional: true,
            ),
            if (pet.photoUrl == null)
              TileCard(
                tiles: [
                  ListTile(
                    leading: const Icon(Icons.add_a_photo_outlined),
                    title: const Text('Ajoute sa photo'),
                    subtitle: const Text("C'est elle qu'on regarde en premier."),
                    onTap: () => showFormSheet(context, PetForm(existing: pet)),
                  ),
                ],
              )
            else if (_photoFailed)
              TileCard(
                tiles: [
                  ListTile(
                    leading: const Icon(Icons.refresh),
                    title: const Text("Sa photo ne s'est pas chargée"),
                    subtitle: const Text("Touche pour réessayer : c'est elle qu'on regarde."),
                    onTap: _retryPhoto,
                  ),
                ],
              ),
            Semantics(
              label: "Aperçu de l'affiche",
              image: true,
              excludeSemantics: true,
              child: Card(
                margin: EdgeInsets.zero,
                clipBehavior: Clip.antiAlias,
                child: FittedBox(
                  child: RepaintBoundary(
                    key: _posterKey,
                    child: LostPoster(
                      notice: LostNotice(
                        pet: pet,
                        since: _since,
                        phone: _phone.text.trim(),
                        place: notesOrNull(_place),
                        signs: notesOrNull(_signs),
                      ),
                      photo: _photo,
                      now: now,
                    ),
                  ),
                ),
              ),
            ),
            Text(
              "Son numéro ${pet.microchip == null && pet.tattoo != null ? 'de tatouage' : 'de puce'} "
              "n'y est pas exprès : des escrocs s'en servent pour se faire "
              "passer pour l'I-CAD. Ne paie personne avant d'avoir revu ${pet.name}.",
              style: theme.textTheme.bodySmall,
            ),
            Semantics(
              header: true,
              child: Text('Préviens aussi', style: theme.textTheme.titleLarge),
            ),
            _WhomToTell(pet),
          ],
        ),
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_error case final error?) InlineError(error),
          AddBar(
            onPressed: _busy ? null : _share,
            icon: Icons.ios_share,
            label: _busy ? 'Un instant…' : "Partager l'affiche",
          ),
        ],
      ),
    );
  }
}

/// Those who hear about animals found in the street.
class _WhomToTell extends ConsumerStatefulWidget {
  const _WhomToTell(this.pet);

  final Pet pet;

  @override
  ConsumerState<_WhomToTell> createState() => _WhomToTellState();
}

class _WhomToTellState extends ConsumerState<_WhomToTell> {
  static final _register = Uri.parse('https://www.i-cad.fr');

  String? _failure;

  Future<void> _openRegister() async {
    setState(() => _failure = null);
    try {
      await ref.read(linkOpenerProvider)(_register);
    } catch (error) {
      debugPrint('$error');
      if (mounted) setState(() => _failure = "Impossible d'ouvrir le site. Va sur i-cad.fr.");
    }
  }

  @override
  Widget build(BuildContext context) {
    final Pet(:species, :microchip, :tattoo) = widget.pet;
    // The others aren't in the register.
    final registered = species == 'dog' || species == 'cat';
    final small = Theme.of(context).textTheme.bodySmall;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TileCard(
          tiles: [
            if (registered)
              ListTile(
                leading: const Icon(Icons.badge_outlined),
                title: const Text("L'I-CAD, le fichier des animaux identifiés"),
                subtitle: Text(
                  [
                    'Déclare sa perte en ligne, dans ton espace.',
                    if (microchip != null) 'Sa puce : ${microchipLabel(microchip)}',
                    if (tattoo != null) 'Son tatouage : $tattoo',
                  ].join('\n'),
                ),
                trailing: const LineEnd.outside(),
                onTap: _openRegister,
              ),
            ListTile(
              leading: const Icon(Icons.local_hospital_outlined),
              title: const Text('Les vétérinaires autour'),
              subtitle: const Text('On leur amène souvent les animaux trouvés.'),
              trailing: const LineEnd.page(),
              onTap: () => context.go('/vets'),
            ),
            const ListTile(
              leading: Icon(Icons.location_city_outlined),
              title: Text('Ta mairie'),
              subtitle: Text('Elle te dira quelle fourrière recueille les animaux perdus.'),
            ),
          ],
        ),
        if (_failure case final failure?) InlineError(failure),
        if (registered)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              "Une fois retrouvé, dis-le aussi à l'I-CAD : sans ça, il y reste déclaré perdu.",
              style: small,
            ),
          ),
      ],
    );
  }
}
