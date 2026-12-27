import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/pet.dart';
import '../../motion.dart';
import '../../notifications/notice_tap.dart';
import '../../providers/pets_provider.dart';
import '../../providers/reminders_provider.dart';
import '../../reminders.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/async_body.dart';
import '../../widgets/choice_chips.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/notices_question.dart';
import '../../widgets/record_tile.dart';
import '../home/widgets/pet_form.dart';
import '../records/add_sheet.dart';
import 'widgets/gesture_hint.dart';
import 'widgets/reminder_actions.dart';
import 'widgets/reminder_calendar.dart';
import 'widgets/reminder_tile.dart';

const _sectionTitles = {
  ReminderUrgency.overdue: 'En retard',
  ReminderUrgency.today: "Aujourd'hui",
  ReminderUrgency.soon: 'Cette semaine',
  ReminderUrgency.later: 'Plus tard',
};

class RemindersScreen extends ConsumerStatefulWidget {
  const RemindersScreen({super.key});

  @override
  ConsumerState<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends ConsumerState<RemindersScreen> {
  bool _calendar = false;

  /// The only pet shown, or null for all of them.
  String? _petId;

  @override
  void initState() {
    super.initState();
    ref.listenManual(noticeTapProvider, (_, tap) {
      // Once this page is built: it may only be opening.
      if (tap != null) scheduleMicrotask(() => _answer(tap));
    }, fireImmediately: true);
  }

  /// Does what a button of a notification is for, as if it had been tapped here.
  Future<void> _answer(NoticeTap tap) async {
    if (!mounted) return;
    ref.read(noticeTapProvider.notifier).set(null);
    final messenger = ScaffoldMessenger.of(context);
    // Someone else may have dealt with it since these were loaded.
    if (!ref.read(upcomingRemindersProvider).isLoading) ref.invalidate(upcomingRemindersProvider);
    final List<DueItem> items;
    try {
      items = await ref.read(upcomingRemindersProvider.future);
    } catch (_) {
      return; // This page already says so.
    }
    if (!mounted) return;
    final due = items.where(tap.isAbout).toList();
    if (due.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(content: Text("C'est déjà noté, ou ce rappel n'existe plus.")),
      );
      return;
    }
    await switch (tap.action) {
      // Only doses can be several.
      NoticeAction.done when due.length > 1 => giveDoses(context, due),
      NoticeAction.done => settleReminder(context, due.single),
      NoticeAction.postpone => postponeReminder(context, due.single),
    };
  }

  /// Without a pet, that comes first.
  void _add(List<Pet> pets) => pets.isEmpty
      ? showFormSheet(context, const PetForm())
      : showAddSheet(context, pets);

  @override
  Widget build(BuildContext context) {
    final reminders = ref.watch(upcomingRemindersProvider);
    final pets = ref.watch(petsProvider).value;
    final add = pets == null
        ? null
        : () => _add([
            for (final pet in pets)
              if (!pet.isInMemory) pet,
          ]);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Rappels'),
        actions: [
          if (reminders.value?.isNotEmpty ?? false)
            IconButton(
              icon: Icon(_calendar ? Icons.view_agenda_outlined : Icons.calendar_month_outlined),
              tooltip: _calendar ? 'Voir la liste' : 'Voir le calendrier',
              onPressed: () => setState(() => _calendar = !_calendar),
            ),
          IconButton(icon: const Icon(Icons.add), tooltip: 'Ajouter', onPressed: add),
          const SizedBox(width: 8),
        ],
      ),
      body: AsyncBody(
        value: reminders,
        onRetry: () => ref.invalidate(upcomingRemindersProvider),
        empty: EmptyState(
          illustration: const LineIllustration('no_reminders'),
          title: 'Aucun rappel à venir',
          subtitle: 'Les vaccins, traitements et visites à venir apparaîtront ici.',
          action: FilledButton.icon(
            onPressed: add,
            icon: const Icon(Icons.add, size: 22),
            label: const Text('Ajouter'),
          ),
        ),
        builder: (items) {
          final due = {for (final item in items) item.petId};
          final options = <String?, String>{
            null: 'Tous',
            for (final pet in pets ?? const <Pet>[])
              if (due.contains(pet.id)) pet.id: pet.name,
          };
          // Its last reminder may have been dealt with since it was chosen.
          final petId = options.containsKey(_petId) ? _petId : null;
          final shown = [
            for (final item in items)
              if (petId == null || item.petId == petId) item,
          ];
          final header = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const NoticesBlocked(margin: EdgeInsets.only(bottom: 20)),
              const GestureHint(margin: EdgeInsets.only(bottom: 20)),
              if (options.length > 2)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: ChoiceChips(
                    options: options,
                    value: petId,
                    onChanged: (petId) => setState(() => _petId = petId),
                  ),
                ),
            ],
          );
          return RefreshIndicator(
            onRefresh: () => ref.refresh(upcomingRemindersProvider.future),
            child: _calendar
                ? ReminderCalendar(shown, header: header)
                : _ReminderList(shown, header: header),
          );
        },
      ),
    );
  }
}

/// Every reminder, the most pressing first.
class _ReminderList extends StatelessWidget {
  const _ReminderList(this.items, {required this.header});

  final List<DueItem> items;
  final Widget header;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
    children: AnimateList(
      interval: AppMotion.durationOrInstant(context, AppMotion.staggerStep),
      effects: [
        FadeEffect(
          duration: AppMotion.durationOrInstant(context, AppMotion.microDuration),
          curve: AppMotion.entranceCurve,
        ),
      ],
      children: [
        header,
        for (final MapEntry(key: urgency, value: title) in _sectionTitles.entries)
          if (items.where((item) => reminderUrgency(item.dueDate) == urgency).toList()
              case final section when section.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(title, style: Theme.of(context).textTheme.titleLarge),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 28),
              child: TileCard(
                // The sections above it come and go.
                key: ValueKey(urgency),
                tiles: [
                  for (final item in section)
                    ReminderTile(
                      item,
                      actions: urgency == ReminderUrgency.later
                          ? ReminderTileActions.none
                          : ReminderTileActions.all,
                    ),
                ],
              ),
            ),
          ],
      ],
    ),
  );
}
