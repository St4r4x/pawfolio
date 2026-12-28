import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../first_year.dart';
import '../../models/pet.dart';
import '../../motion.dart';
import '../../providers/clock_provider.dart';
import '../../providers/pet_records_provider.dart';
import '../../providers/pets_provider.dart';
import '../../theme.dart';
import '../../widgets/add_bar.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/load_error.dart';
import '../../widgets/pet_avatar.dart';
import '../../widgets/round_button.dart';
import '../../widgets/skeleton.dart';
import '../records/add_sheet.dart';
import 'widgets/daily_card.dart';
import 'widgets/export_sheet.dart';
import 'widgets/first_year_card.dart';
import 'widgets/pet_album.dart';
import 'widgets/pet_history.dart';
import 'widgets/pet_identity_card.dart';
import 'widgets/pet_tiles.dart';
import 'widgets/pet_tools.dart';

Pet? _findPet(List<Pet>? pets, String petId) =>
    pets?.where((pet) => pet.id == petId).firstOrNull;

/// A pet's page: where each part of its health stands, then what comes back every day, what
/// it is, its last photos, what is needed now and then, and the last things done.
class PetDetailScreen extends ConsumerWidget {
  const PetDetailScreen({required this.petId, super.key});

  final String petId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Deleted from its edit form, the pet takes its page away with it.
    ref.listen(petsProvider, (previous, next) {
      if (_findPet(previous?.value, petId) != null &&
          next.hasValue &&
          _findPet(next.value, petId) == null) {
        context.go('/');
      }
    });

    final pets = ref.watch(petsProvider);
    final pet = _findPet(pets.value, petId);
    if (pet == null) {
      return Scaffold(
        appBar: AppBar(),
        body: switch (pets) {
          AsyncValue(hasValue: true) => const EmptyState(
            illustration: LineIllustration('no_pets'),
            title: "Cet animal n'existe plus",
          ),
          AsyncError(:final error) => LoadError(
            error: error,
            onRetry: () => ref.invalidate(petsProvider),
          ),
          _ => const SkeletonPage(),
        },
      );
    }

    final records = ref.watch(petRecordsProvider(petId));
    return Scaffold(
      // Typing happens in sheets above this page: it has no reason to move.
      resizeToAvoidBottomInset: false,
      body: RefreshIndicator(
        edgeOffset: MediaQuery.paddingOf(context).top + kToolbarHeight,
        onRefresh: () async => refreshPetRecords(ref, petId),
        child: CustomScrollView(
          slivers: [
            _PortraitBar(pet: pet),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
              sliver: SliverList.list(
                children: [
                  ...records.when(
                    // After a change, the page stays as it is until the answer comes.
                    skipLoadingOnReload: true,
                    loading: () => const [PetTilesSkeleton()],
                    error: (error, _) => [
                      LoadError(error: error, onRetry: () => refreshPetRecords(ref, petId)),
                    ],
                    data: (records) => [
                      PetTiles(pet: pet, records: records),
                      if (isInFirstYear(pet, now: ref.watch(clockProvider)()))
                        FirstYearCard(pet: pet, records: records),
                      DailyCard(pet: pet, records: records),
                      PetIdentityCard(pet: pet),
                      PetAlbum(pet: pet, records: records),
                      PetTools(pet: pet, records: records),
                      LatestHistory(pet: pet, records: records),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: AddBar(onPressed: () => showAddSheet(context, [pet])),
    );
  }
}

/// The portrait with the pet's name on it, which shrinks into a plain title bar as the page
/// scrolls.
class _PortraitBar extends ConsumerWidget {
  const _PortraitBar({required this.pet});

  final Pet pet;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final topInset = MediaQuery.paddingOf(context).top;
    final name = _Name(pet: pet, now: ref.watch(clockProvider)());

    return SliverLayoutBuilder(
      builder: (context, constraints) {
        // A photo is worth more room than a drawing, and a long name or enlarged text takes
        // what it needs, under the buttons.
        final height = math.max(
          pet.photoUrl == null ? 190.0 : 250.0,
          kToolbarHeight + name.heightIn(context, constraints.crossAxisExtent),
        );
        // Not before the name on the portrait has faded away, or it would be there twice.
        final collapsed = constraints.scrollOffset > height - kToolbarHeight - 8;
        return SliverAppBar(
          pinned: true,
          expandedHeight: height,
          automaticallyImplyLeading: false,
          systemOverlayStyle: collapsed ? null : _statusBarOver(pet),
          leadingWidth: 68,
          leading: Navigator.canPop(context)
              ? Center(child: RoundButton.back(context))
              : null,
          title: ExcludeSemantics(
            excluding: !collapsed,
            child: AnimatedOpacity(
              opacity: collapsed ? 1 : 0,
              duration: AppMotion.durationOrInstant(context, AppMotion.microDuration),
              child: Text(pet.name),
            ),
          ),
          actions: [
            RoundButton(
              icon: Icons.more_horiz,
              tooltip: 'Autres actions',
              onPressed: () => showPetSheet(context, pet),
            ),
            const SizedBox(width: 16),
          ],
          flexibleSpace: FlexibleSpaceBar(
            background: Stack(
              fit: StackFit.expand,
              children: [
                if (pet.photoUrl == null) ...[
                  // Next to the name, not behind it.
                  ColoredBox(color: speciesBackdrop(pet.species)),
                  Row(
                    children: [
                      const Spacer(flex: 2),
                      Expanded(
                        flex: 3,
                        child: Padding(
                          padding: EdgeInsets.only(top: topInset),
                          child: PetPortrait(pet: pet),
                        ),
                      ),
                    ],
                  ),
                ] else ...[
                  PetPortrait(pet: pet),
                  _Shade(alignment: Alignment.topCenter, height: topInset * 2),
                  _Shade(alignment: Alignment.bottomCenter, height: height * 0.7),
                ],
                Align(alignment: Alignment.bottomLeft, child: name),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Dark icons over a drawing, whose backdrop is light in dark mode too, and
/// light ones over a photo, on top of a shade.
SystemUiOverlayStyle _statusBarOver(Pet pet) {
  final dark = pet.photoUrl == null;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: dark ? Brightness.dark : Brightness.light,
    // iOS names the brightness of what is behind the icons.
    statusBarBrightness: dark ? Brightness.light : Brightness.dark,
  );
}

/// Darkens one edge of a photo, for what is written on it.
class _Shade extends StatelessWidget {
  const _Shade({required this.alignment, required this.height});

  final Alignment alignment;
  final double height;

  @override
  Widget build(BuildContext context) => Align(
    alignment: alignment,
    child: Container(
      height: height,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: alignment,
          end: -alignment,
          colors: const [Colors.black87, Colors.transparent],
        ),
      ),
    ),
  );
}

/// The pet's name, and what it is.
class _Name extends StatelessWidget {
  const _Name({required this.pet, required this.now});

  final Pet pet;
  final DateTime now;

  static const _margin = EdgeInsets.fromLTRB(20, 8, 20, 16);

  /// The backdrop of a drawing is light in dark mode too.
  static final _ink = pawfolioTheme.colorScheme.onSurface;

  bool get _onPhoto => pet.photoUrl != null;

  /// Next to a drawing, only its half is free.
  double get _share => _onPhoto ? 1 : 0.48;

  List<Text> _lines(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final color = _onPhoto ? Colors.white : _ink;
    final details = text.bodyMedium!.copyWith(color: color, fontWeight: FontWeight.w600);
    return [
      Text(
        pet.name,
        style: text.headlineMedium!.copyWith(color: color),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      // Next to a drawing, a line would break in its middle.
      Text(breedAndAge(pet, now: now).join(_onPhoto ? ' · ' : '\n'), style: details),
      if (deathLabel(pet) case final death?) Text(death, style: details),
    ];
  }

  /// The room it takes on a page of that [width], known before the page is laid out: the
  /// height of a title bar is.
  double heightIn(BuildContext context, double width) {
    var height = _margin.vertical;
    for (final line in _lines(context)) {
      final painter = TextPainter(
        text: TextSpan(
          text: line.data,
          style: MediaQuery.boldTextOf(context)
              ? line.style!.copyWith(fontWeight: FontWeight.bold)
              : line.style,
        ),
        maxLines: line.maxLines,
        ellipsis: line.maxLines == null ? null : '…',
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
      )..layout(maxWidth: (width - _margin.horizontal) * _share);
      height += painter.height;
      painter.dispose();
    }
    return height;
  }

  @override
  Widget build(BuildContext context) {
    final [name, ...details] = _lines(context);
    return Padding(
      padding: _margin,
      child: FractionallySizedBox(
        widthFactor: _share,
        alignment: Alignment.bottomLeft,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [Semantics(header: true, child: name), ...details],
        ),
      ),
    );
  }
}
