import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/pet_records_provider.dart';
import '../../providers/pets_provider.dart';
import '../../providers/reminders_provider.dart';
import '../../reminders.dart';
import '../../widgets/add_bar.dart';
import '../../widgets/pet_avatar.dart';
import '../../widgets/record_tile.dart';
import '../reminders/widgets/reminder_tile.dart';

/// The frame of a pet's page about one kind of record.
class RecordsScaffold extends ConsumerWidget {
  const RecordsScaffold({
    required this.title,
    required this.petId,
    required this.body,
    this.onAdd,
    this.bottomBar,
    super.key,
  });

  final String title;
  final String petId;

  /// Null while adding is not possible.
  final VoidCallback? onAdd;

  /// In place of the button that adds a record.
  final Widget? bottomBar;
  final Widget body;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pet = ref.watch(petsProvider).value?.where((pet) => pet.id == petId).firstOrNull;
    return Scaffold(
      // Typing happens in sheets above this page: it has no reason to move.
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        title: Text(title),
        actions: [
          if (pet != null)
            Padding(
              padding: const EdgeInsets.only(right: 20),
              child: Semantics(
                label: pet.name,
                child: PetAvatar(species: pet.species, radius: 18, photoUrl: pet.photoUrl),
              ),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => refreshPetRecords(ref, petId),
        child: body,
      ),
      bottomNavigationBar: bottomBar ?? AddBar(onPressed: onAdd),
    );
  }
}

/// What is due soon among a pet's records of one kind, ready to be dealt with.
class PendingReminders extends ConsumerWidget {
  const PendingReminders({
    required this.petId,
    required this.source,
    this.next = 'Historique',
    super.key,
  });

  final String petId;
  final ReminderSource source;

  /// See [RecordSection.next].
  final String? next;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = [
      for (final item in ref.watch(upcomingRemindersProvider).value ?? const <DueItem>[])
        if (item.petId == petId &&
            item.source == source &&
            item.urgency != ReminderUrgency.later &&
            // Ticked on the treatment itself, right below.
            item.dose == null)
          item,
    ];
    if (pending.isEmpty) return const SizedBox.shrink();
    return RecordSection(
      title: 'À faire',
      tiles: [
        for (final item in pending)
          ReminderTile(item, actions: ReminderTileActions.all, opensPet: false),
      ],
      next: next,
    );
  }
}

/// What comes before a page's main list: a titled card, then the title of that
/// list, which needs none on its own.
class RecordSection extends StatelessWidget {
  const RecordSection({required this.title, required this.tiles, this.next, super.key});

  final String title;
  final List<Widget> tiles;

  /// The main list's title. Null when it is empty, or when another section comes
  /// first.
  final String? next;

  @override
  Widget build(BuildContext context) {
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Semantics(
        header: true,
        child: Text(text, style: Theme.of(context).textTheme.titleLarge),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        heading(title),
        TileCard(tiles: tiles),
        const SizedBox(height: 28),
        if (next case final next?) heading(next),
      ],
    );
  }
}
