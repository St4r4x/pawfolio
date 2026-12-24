import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/pets_provider.dart';
import '../../providers/reminders_provider.dart';
import '../../reminders.dart';
import '../../widgets/add_bar.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/pet_avatar.dart';
import '../../widgets/record_tile.dart';
import '../reminders/widgets/reminder_tile.dart';

/// The frame of a pet's page about one kind of record.
class RecordsScaffold extends ConsumerWidget {
  const RecordsScaffold({
    required this.title,
    required this.petId,
    required this.form,
    required this.body,
    super.key,
  });

  final String title;
  final String petId;

  /// Opened by the "Ajouter" button.
  final Widget form;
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
      body: body,
      bottomNavigationBar: AddBar(onPressed: () => showFormSheet(context, form)),
    );
  }
}

/// What is due soon among a pet's records of one kind, ready to be dealt with.
class PendingReminders extends ConsumerWidget {
  const PendingReminders({required this.petId, required this.source, super.key});

  final String petId;
  final ReminderSource source;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = [
      for (final item in ref.watch(upcomingRemindersProvider).value ?? const <DueItem>[])
        if (item.petId == petId && item.source == source && item.urgency != ReminderUrgency.later)
          item,
    ];
    if (pending.isEmpty) return const SizedBox.shrink();
    final title = Theme.of(context).textTheme.titleLarge;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('À faire', style: title),
        const SizedBox(height: 12),
        TileCard(
          tiles: [
            for (final item in pending)
              ReminderTile(item, actions: ReminderTileActions.all, opensPet: false),
          ],
        ),
        const SizedBox(height: 28),
        Text('Historique', style: title),
        const SizedBox(height: 12),
      ],
    );
  }
}
