import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../models/pet.dart';
import '../../motion.dart';
import '../../providers/pet_records_provider.dart';
import '../../providers/pets_provider.dart';
import '../../widgets/add_bar.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/load_error.dart';
import '../../widgets/pet_avatar.dart';
import '../../widgets/round_button.dart';
import '../../widgets/skeleton.dart';
import '../home/widgets/pet_form.dart';
import '../records/add_sheet.dart';
import 'widgets/breed_predispositions.dart';
import 'widgets/export_sheet.dart';
import 'widgets/journal_card.dart';
import 'widgets/pet_history.dart';
import 'widgets/pet_identity_card.dart';
import 'widgets/pet_tiles.dart';

/// How far the page's rounded top rises over the portrait.
const _overlap = 28.0;

Pet? _findPet(List<Pet>? pets, String petId) =>
    pets?.where((pet) => pet.id == petId).firstOrNull;

/// A pet's page: its portrait, where each part of its health stands, and
/// everything that was done, year by year.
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
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
              sliver: SliverList.list(
                children: [
                  _Identity(pet: pet),
                  const SizedBox(height: 20),
                  ...records.when(
                    // After a change, the page stays as it is until the answer comes.
                    skipLoadingOnReload: true,
                    loading: () => const [PetTilesSkeleton()],
                    error: (error, _) => [
                      LoadError(error: error, onRetry: () => refreshPetRecords(ref, petId)),
                    ],
                    data: (records) => [
                      PetTiles(pet: pet, records: records),
                      const SizedBox(height: 12),
                      // Nothing is left to note about a pet that died.
                      if (!pet.isInMemory || records.journal.isNotEmpty) ...[
                        JournalCard(petId: petId, last: records.journal.firstOrNull),
                        const SizedBox(height: 12),
                      ],
                      PetIdentityCard(pet: pet, documentCount: records.documents.length),
                      const SizedBox(height: 28),
                      PetHistory(pet: pet, records: records),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: AddBar(onPressed: () => showAddSheet(context, {petId: pet.name})),
    );
  }
}

/// The portrait, which shrinks into a plain title bar as the page scrolls.
class _PortraitBar extends StatelessWidget {
  const _PortraitBar({required this.pet});

  final Pet pet;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final topInset = MediaQuery.paddingOf(context).top;
    // Held sideways, a phone has little height to give to a picture.
    final height = (MediaQuery.sizeOf(context).height * 0.4).clamp(180.0, 330.0) - topInset;

    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final collapsed = constraints.scrollOffset > height - kToolbarHeight - _overlap - 24;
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
              icon: Icons.ios_share,
              tooltip: 'Exporter',
              onPressed: () => showExportSheet(context, pet),
            ),
            const SizedBox(width: 8),
            RoundButton(
              icon: Icons.edit_outlined,
              tooltip: 'Modifier ${pet.name}',
              onPressed: () => showFormSheet(context, PetForm(existing: pet)),
            ),
            const SizedBox(width: 16),
          ],
          flexibleSpace: FlexibleSpaceBar(
            background: Stack(
              fit: StackFit.expand,
              children: [
                PetPortrait(pet: pet),
                if (pet.photoUrl != null) _StatusBarShade(height: topInset * 2),
              ],
            ),
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(_overlap),
            child: Container(
              height: _overlap,
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(_overlap)),
              ),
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

class _StatusBarShade extends StatelessWidget {
  const _StatusBarShade({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: Container(
      height: height,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.black54, Colors.transparent],
        ),
      ),
    ),
  );
}

class _Identity extends StatelessWidget {
  const _Identity({required this.pet});

  final Pet pet;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(header: true, child: Text(pet.name, style: theme.textTheme.headlineMedium)),
        Row(
          children: [
            Flexible(
              child: Text(
                petDescription(pet),
                style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
              ),
            ),
            // Of no use any more for a pet that died.
            if (pet.breed case final breed? when !pet.isInMemory)
              BreedPredispositionsButton(breed: breed),
          ],
        ),
        if (deathLabel(pet) case final death?)
          Text(death, style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
      ],
    );
  }
}
