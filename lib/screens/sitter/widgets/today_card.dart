import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../doses.dart';
import '../../../formatting.dart';
import '../../../models/moment.dart';
import '../../../models/sitter_sheet.dart';
import '../../../moments.dart';
import '../../../providers/clock_provider.dart';
import '../../../theme.dart';
import '../../../widgets/large_text.dart';
import '../../../widgets/record_icons.dart';
import '../../../widgets/record_tile.dart';
import '../sitter_actions.dart';

/// What to do for a pet today, and one tap to say that it is done.
class TodayCard extends ConsumerWidget {
  const TodayCard(
    this.it, {
    required this.secret,
    required this.names,
    this.isPreview = false,
    super.key,
  });

  final PetInCare it;
  final String secret;

  /// What to call whoever noted something, by id.
  final Map<String, String> names;

  /// Whether this only shows what someone else will see.
  final bool isPreview;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    return TileCard(
      tiles: [
        for (final (course, dose) in it.dosesOf(now))
          _TodayTile(
            icon: Icons.medication_outlined,
            title: course.name,
            lines: [
              [
                [
                  if (daysUntil(dose.day, now: now) < 0) 'Hier à',
                  timeLabel(dose.time),
                ].join(' '),
                ?course.amount,
              ].join(' · '),
              if (course.tickOf(dose) case final tick?)
                capitalized(tickLabel(tick, names, now: now) ?? 'noté')
              else
                ?course.notes,
            ],
            isDone: course.isGiven(dose),
            action: course.isGiven(dose) || !dose.isReady(now: now)
                ? null
                : (
                    label: 'Donné',
                    spoken: 'Noter que ${course.name} est donné',
                    run: isPreview ? null : () => giveForSitter(context, secret, course, dose),
                  ),
            onTakenBack: course.tickOf(dose)?.by == sitterId && !isPreview
                ? () => takeBackForSitter(context, secret, course, dose)
                : null,
          ),
        for (final kind in MomentKind.of(it.pet.species))
          _momentTile(context, kind, it.moments.latest(kind), now),
      ],
    );
  }

  Widget _momentTile(BuildContext context, MomentKind kind, Moment? latest, DateTime now) {
    final isToday = latest != null && daysUntil(latest.at, now: now) == 0;
    final count = it.moments.countToday(kind, now: now);
    final meals = kind == MomentKind.meal ? it.mealsPerDay : null;
    return _TodayTile(
      icon: momentIcon(kind),
      title: kind.label,
      lines: [
        if (meals != null)
          "$count sur $meals aujourd'hui"
        else
          switch (count) {
            0 => "Rien de noté aujourd'hui",
            1 => "1 aujourd'hui",
            _ => "$count aujourd'hui",
          },
        if (latest != null)
          '${count == 0 ? 'Dernier' : 'Noté'} ${momentLabel(latest, names, now: now)}',
      ],
      isDone: meals != null && count >= meals,
      action: (
        label: 'Noter',
        spoken: switch (kind) {
          MomentKind.meal => 'Noter un repas de ${it.pet.name}',
          MomentKind.walk => 'Noter une sortie de ${it.pet.name}',
        },
        run: isPreview ? null : () => noteForSitter(context, secret, it, kind),
      ),
      onTakenBack: isToday && latest.by == sitterId && !isPreview
          ? () => forgetForSitter(context, secret, latest)
          : null,
    );
  }
}

typedef _Action = ({String label, String spoken, Future<void> Function()? run});

/// Something to do today: what it is, what was noted, and the button to note it. It stays
/// pressed until the server has answered.
class _TodayTile extends StatefulWidget {
  const _TodayTile({
    required this.icon,
    required this.title,
    required this.lines,
    required this.isDone,
    required this.action,
    required this.onTakenBack,
  });

  final IconData icon;
  final String title;
  final List<String> lines;
  final bool isDone;

  /// Null when there is nothing left to say, or when it is too early.
  final _Action? action;

  /// Null when the last thing noted isn't theirs to erase.
  final Future<void> Function()? onTakenBack;

  @override
  State<_TodayTile> createState() => _TodayTileState();
}

class _TodayTileState extends State<_TodayTile> {
  bool _saving = false;

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _saving = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLarge = usesLargeText(context);
    VoidCallback? unlessSaving(Future<void> Function()? action) =>
        _saving || action == null ? null : () => _run(action);
    final button = switch (widget.action) {
      null => null,
      (:final label, :final spoken, :final run) => OutlinedButton.icon(
        style: OutlinedButton.styleFrom(shape: const StadiumBorder()),
        onPressed: unlessSaving(run),
        icon: const Icon(Icons.check, size: 18),
        label: Text(label, semanticsLabel: spoken),
      ),
    };
    final takeBack = switch (widget.onTakenBack) {
      null => null,
      final takeBack => TextButton(
        // In line with the text above when it is below.
        style: button == null
            ? null
            : TextButton.styleFrom(padding: EdgeInsets.zero, alignment: Alignment.centerLeft),
        onPressed: unlessSaving(takeBack),
        child: Text('Annuler', semanticsLabel: 'Annuler : ${widget.title}'),
      ),
    };
    final atEnd = isLarge ? null : button ?? takeBack;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 14,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: widget.isDone
                ? Icon(
                    Icons.check_circle,
                    color: StatusColors.of(context).onTrack.strong,
                    semanticLabel: 'Fait',
                  )
                : Icon(widget.icon),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.title, style: theme.textTheme.titleMedium),
                for (final line in widget.lines) Text(line, style: theme.textTheme.bodySmall),
                if (takeBack != null && takeBack != atEnd) takeBack,
                if (isLarge && button != null)
                  Padding(padding: const EdgeInsets.only(top: 8), child: button),
              ],
            ),
          ),
          ?atEnd,
        ],
      ),
    );
  }
}
