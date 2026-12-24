import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../models/pet.dart';
import '../../motion.dart';
import '../../providers/pets_provider.dart';
import '../../providers/reminders_provider.dart';
import '../../reminders.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/async_body.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/pet_avatar.dart';
import '../../widgets/record_tile.dart';
import '../../widgets/reminder_tile.dart';
import '../../widgets/status_pill.dart';
import 'widgets/pet_form.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Reminders come sorted, so the first one of each pet is its most pressing.
    final reminders = ref.watch(upcomingRemindersProvider).value ?? const [];
    final nextReminderByPet = <String, DueItem>{};
    for (final reminder in reminders) {
      nextReminderByPet.putIfAbsent(reminder.petId, () => reminder);
    }

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [Icon(Icons.pets), SizedBox(width: 8), Text('Pawfolio')],
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(petsProvider);
          ref.invalidate(upcomingRemindersProvider);
        },
        child: ListView(
          // Room at the bottom for the last card to clear the + button.
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 96),
          children: [
            if (reminders.isNotEmpty) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('À venir', style: Theme.of(context).textTheme.titleLarge),
                  TextButton(
                    onPressed: () => context.go('/reminders'),
                    child: const Text('Voir tout'),
                  ),
                ],
              ),
              TileCard(tiles: [for (final item in reminders.take(3)) ReminderTile(item)]),
              const SizedBox(height: 28),
              Text('Mes animaux', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
            ],
            AsyncBody(
              value: ref.watch(petsProvider),
              onRetry: () => ref.invalidate(petsProvider),
              empty: const EmptyState(
                illustration: LineIllustration('no_pets'),
                title: 'Aucun animal pour le moment',
                subtitle: 'Ajoute ton premier animal avec le bouton + ci-dessous.',
              ),
              builder: (pets) => Column(
                spacing: 12,
                children: AnimateList(
                  interval: AppMotion.durationOrInstant(context, AppMotion.staggerStep),
                  effects: [
                    FadeEffect(
                      duration: AppMotion.durationOrInstant(context, AppMotion.microDuration),
                      curve: AppMotion.entranceCurve,
                    ),
                    SlideEffect(
                      begin: const Offset(0, 0.08),
                      end: Offset.zero,
                      duration: AppMotion.durationOrInstant(context, AppMotion.microDuration),
                      curve: AppMotion.entranceCurve,
                    ),
                  ],
                  children: [
                    for (final pet in pets)
                      _PetCard(pet: pet, nextReminder: nextReminderByPet[pet.id]),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Ajouter un animal',
        onPressed: () => showFormSheet(context, const PetForm()),
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _PetCard extends StatelessWidget {
  const _PetCard({required this.pet, required this.nextReminder});

  final Pet pet;
  final DueItem? nextReminder;

  @override
  Widget build(BuildContext context) {
    final nextReminder = this.nextReminder;
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
        leading: PetAvatar(species: pet.species, radius: 28, photoUrl: pet.photoUrl),
        title: Text(pet.name),
        subtitle: Text(
          pet.breed ?? speciesLabel(pet.species),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (nextReminder != null) StatusPill.forPet(reminderUrgency(nextReminder.dueDate)),
            IconButton(
              icon: const Icon(Icons.edit_outlined, size: 20),
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              tooltip: 'Modifier ${pet.name}',
              onPressed: () => showFormSheet(context, PetForm(existing: pet)),
            ),
          ],
        ),
        onTap: () => context.push('/pets/${pet.id}'),
      ),
    );
  }
}
