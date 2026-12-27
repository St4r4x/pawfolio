import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../browser.dart';
import '../../../notices.dart';
import '../../../notifications/reminder_scheduler.dart';
import '../../../providers/calendar_feed_provider.dart';
import '../../../providers/notices_provider.dart';
import '../../../providers/push_provider.dart';
import '../../../widgets/app_form_sheet.dart';
import '../../../widgets/calendar_tile.dart';
import '../../../widgets/date_field.dart';
import '../../../widgets/push_tile.dart';
import '../../../widgets/record_tile.dart';

/// When the phone announces reminders, and whether it may.
class NoticesSection extends ConsumerWidget {
  const NoticesSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notices = ref.watch(noticesProvider).value ?? const NoticeChoices();
    final inBrowser = ref.watch(browserProvider) != null;
    final push = ref.watch(pushProvider).value;
    final colors = Theme.of(context).colorScheme;
    return TileCard(
      tiles: [
        if (push != null && push != PushState.unavailable) const PushTile(),
        // For the iPhones that are too old. Those that already follow it can still stop.
        if (inBrowser &&
            (push == PushState.unavailable || ref.watch(calendarFeedProvider).value != null))
          const CalendarTile(),
        if (ref.watch(noticesAllowedProvider).value == false)
          ListTile(
            leading: const Icon(Icons.notifications_off_outlined),
            title: const Text('Notifications bloquées'),
            subtitle: const Text("Touche ici pour les autoriser dans les réglages d'Android"),
            trailing: Icon(Icons.open_in_new, size: 20, color: colors.onSurfaceVariant),
            onTap: () => ref.read(reminderSchedulerProvider).openPhoneSettings(),
          ),
        for (final kind in NoticeKind.values)
          ListTile(
            leading: Icon(switch (kind) {
              NoticeKind.care => Icons.vaccines_outlined,
              NoticeKind.appointment => Icons.medical_services_outlined,
            }),
            title: Text(kind.label),
            subtitle: Text(notices[kind].label),
            trailing: Icon(
              Icons.edit_outlined,
              size: 20,
              color: colors.onSurfaceVariant,
              semanticLabel: 'Modifier',
            ),
            onTap: () => showFormSheet(
              context,
              _NoticeForm(kind: kind, times: notices[kind]),
            ),
          ),
        // A calendar has no way to know that it was given.
        if (!inBrowser || push != PushState.unavailable)
          SwitchListTile(
            secondary: const Icon(Icons.alarm_on),
            title: const Text('Prise oubliée'),
            subtitle: Text(
              'La redire ${doseRepeatedAfter.inMinutes} minutes après, si personne ne l\'a cochée',
            ),
            value: notices.repeatsDoses,
            onChanged: ref.read(noticesProvider.notifier).repeatDoses,
          ),
      ],
    );
  }
}

class _NoticeForm extends ConsumerStatefulWidget {
  const _NoticeForm({required this.kind, required this.times});

  final NoticeKind kind;
  final NoticeTimes times;

  @override
  ConsumerState<_NoticeForm> createState() => _NoticeFormState();
}

class _NoticeFormState extends ConsumerState<_NoticeForm> {
  late TimeOfDay? _dayBefore = widget.times.dayBefore;
  late TimeOfDay? _sameDay = widget.times.sameDay;

  @override
  Widget build(BuildContext context) {
    // The only kind with both times.
    final suggestions = NoticeKind.appointment.usual;
    final byCalendar =
        ref.watch(browserProvider) != null && ref.watch(pushProvider).value == PushState.unavailable;
    final byAndroid = ref.watch(browserProvider) == null;
    final onlyOnTheDay =
        widget.kind == NoticeKind.appointment && _dayBefore == null && _sameDay != null;
    return AppFormSheet(
      title: 'Rappels des ${widget.kind.label.toLowerCase()}',
      validate: () => null,
      onSave: (container) => container
          .read(noticesProvider.notifier)
          .change(widget.kind, NoticeTimes(dayBefore: _dayBefore, sameDay: _sameDay)),
      fields: [
        TimeField(
          label: 'La veille',
          time: _dayBefore,
          placeholder: 'Pas de notification',
          suggestion: suggestions.dayBefore!,
          onChanged: (time) => setState(() => _dayBefore = time),
        ),
        TimeField(
          label: 'Le jour même',
          time: _sameDay,
          placeholder: 'Pas de notification',
          suggestion: suggestions.sameDay!,
          onChanged: (time) => setState(() => _sameDay = time),
        ),
        Text(
          [
            if (byCalendar) 'Ce sont les alertes des rappels que tu suis dans ton calendrier.',
            if (byAndroid) "Android peut les envoyer jusqu'à une heure plus tard.",
            if (!byCalendar && widget.kind == NoticeKind.care && (_dayBefore ?? _sameDay) != null)
              'Ce qui est toujours à faire est rappelé une fois, ${NoticeTimes.daysLate} jours après.',
            if (onlyOnTheDay)
              'Un rendez-vous trop tôt pour être annoncé le jour même le sera la veille au soir.',
          ].join(' '),
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}
