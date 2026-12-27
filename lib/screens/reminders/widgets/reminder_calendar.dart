import 'package:animations/animations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../doses.dart';
import '../../../formatting.dart';
import '../../../motion.dart';
import '../../../providers/clock_provider.dart';
import '../../../reminders.dart';
import '../../../theme.dart';
import '../../../widgets/record_tile.dart';
import 'reminder_tile.dart';

/// How fast to throw a month aside, in logical pixels per second.
const _flick = 300.0;

const _weekdays = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];

/// The reminders month by month, then those of the day picked.
class ReminderCalendar extends ConsumerStatefulWidget {
  const ReminderCalendar(this.items, {required this.header, super.key});

  /// Sorted, at least one.
  final List<DueItem> items;
  final Widget header;

  @override
  ConsumerState<ReminderCalendar> createState() => _ReminderCalendarState();
}

class _ReminderCalendarState extends ConsumerState<ReminderCalendar> {
  late final DateTime _today = DateUtils.dateOnly(ref.read(clockProvider)());
  late DateTime _day = _today;

  /// Which way the last change of month went.
  bool _isGoingBack = false;

  List<DueItem> _dueOn(DateTime day) => [
    for (final item in widget.items)
      if (DateUtils.isSameDay(item.dueDate, day)) item,
  ];

  /// The treatments over several days with something left to give on [day]. The very
  /// next dose is a reminder like any other.
  List<(DueItem, List<Dose>)> _dosesOn(DateTime day) => [
    for (final item in widget.items)
      if (item.course case final course? when item.dueDate.isBefore(day))
        if ([
              for (final dose in course.dosesOn(day))
                if (!course.isGiven(dose)) dose,
            ]
            case final doses when doses.isNotEmpty)
          (item, doses),
  ];

  /// Lands on today, or on the first day with something to do.
  void _show(DateTime month) {
    final days = [
      for (var i = 0; i < DateUtils.getDaysInMonth(month.year, month.month); i++)
        DateTime(month.year, month.month, i + 1),
    ];
    setState(() {
      _isGoingBack = month.isBefore(DateTime(_day.year, _day.month));
      _day = DateUtils.isSameMonth(month, _today)
          ? _today
          : days.where((day) => _dueOn(day).isNotEmpty).firstOrNull ?? month;
    });
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final month = DateTime(_day.year, _day.month);
    // Nothing is left to do before the first reminder.
    final first = widget.items.first.dueDate.isBefore(_today) ? widget.items.first.dueDate : _today;
    final due = _dueOn(_day);
    final doses = _dosesOn(_day);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      children: [
        widget.header,
        Card(
          // The days slide under the finger, as the pages of a real one turn.
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onHorizontalDragEnd: (details) => switch (details.primaryVelocity ?? 0) {
              < -_flick => _show(DateTime(month.year, month.month + 1)),
              > _flick when month.isAfter(first) => _show(DateTime(month.year, month.month - 1)),
              _ => null,
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
              child: Column(
                children: [
                  Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.chevron_left),
                        tooltip: 'Mois précédent',
                        onPressed: month.isAfter(first)
                            ? () => _show(DateTime(month.year, month.month - 1))
                            : null,
                      ),
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            capitalized(monthLabel(month)),
                            style: text.titleMedium,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.chevron_right),
                        tooltip: 'Mois suivant',
                        onPressed: () => _show(DateTime(month.year, month.month + 1)),
                      ),
                    ],
                  ),
                  ExcludeSemantics(
                    child: Row(
                      children: [
                        for (final weekday in _weekdays)
                          Expanded(
                            child: Text(weekday, style: text.bodySmall, textAlign: TextAlign.center),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  // Some months take five weeks, others six.
                  AnimatedSize(
                    duration: AppMotion.durationOrInstant(context, AppMotion.transitionDuration),
                    curve: AppMotion.microCurve,
                    alignment: Alignment.topCenter,
                    child: PageTransitionSwitcher(
                      duration: AppMotion.durationOrInstant(context, AppMotion.transitionDuration),
                      reverse: _isGoingBack,
                      layoutBuilder: (months) => Stack(children: months),
                      transitionBuilder: (child, animation, secondaryAnimation) =>
                          SharedAxisTransition(
                            animation: animation,
                            secondaryAnimation: secondaryAnimation,
                            transitionType: SharedAxisTransitionType.horizontal,
                            fillColor: Colors.transparent,
                            child: child,
                          ),
                      child: _buildMonth(month),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
        Semantics(
          header: true,
          child: Text(capitalized(weekdayDate(_day)), style: text.titleLarge),
        ),
        const SizedBox(height: 12),
        if (due.isEmpty && doses.isEmpty)
          Text('Rien de prévu ce jour-là.', style: text.bodyMedium)
        else
          TileCard(
            key: ValueKey(_day),
            tiles: [
              for (final item in due)
                ReminderTile(
                  item,
                  actions: item.urgency == ReminderUrgency.later
                      ? ReminderTileActions.none
                      : ReminderTileActions.all,
                ),
              for (final (item, doses) in doses)
                RecordTile(
                  icon: reminderIcon(item.source),
                  title: item.title,
                  details: [item.petName, timesLabel([for (final dose in doses) dose.time])],
                ),
            ],
          ),
      ],
    );
  }

  Widget _buildMonth(DateTime month) => Column(
    key: ValueKey(month),
    children: [
      // From the Monday before the 1st, to the end of the last week.
      for (
        var monday = DateTime(month.year, month.month, 2 - month.weekday);
        monday.isBefore(DateTime(month.year, month.month + 1));
        monday = DateTime(monday.year, monday.month, monday.day + 7)
      )
        Row(
          children: [
            for (var i = 0; i < 7; i++)
              Expanded(child: _buildDay(DateUtils.addDaysToDate(monday, i), month)),
          ],
        ),
    ],
  );

  Widget _buildDay(DateTime day, DateTime month) => DateUtils.isSameMonth(day, month)
      ? _Day(
          day,
          due: _dueOn(day),
          hasDoses: _dosesOn(day).isNotEmpty,
          isToday: day == _today,
          isSelected: day == _day,
          onTap: () => setState(() => _day = day),
        )
      : const SizedBox();
}

/// A day, with a dot for each reminder, up to three, in the color of its status. Doses
/// share a gray one: some treatments last a lifetime.
class _Day extends StatelessWidget {
  const _Day(
    this.day, {
    required this.due,
    required this.hasDoses,
    required this.isToday,
    required this.isSelected,
    required this.onTap,
  });

  final DateTime day;
  final List<DueItem> due;
  final bool hasDoses;
  final bool isToday;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final circle = MediaQuery.textScalerOf(context).scale(16) + 20;
    final dots = [
      for (final item in due.take(3)) StatusColors.of(context).forUrgency(item.status).strong,
      if (hasDoses) colors.onSurfaceVariant,
    ];
    return Semantics(
      button: true,
      selected: isSelected,
      label: [
        capitalized(weekdayDate(day)),
        if (isToday) "aujourd'hui",
        if (due.isNotEmpty) due.length == 1 ? '1 rappel' : '${due.length} rappels',
        if (hasDoses) 'traitement en cours',
      ].join(', '),
      excludeSemantics: true,
      onTap: onTap,
      child: InkResponse(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Column(
            children: [
              Container(
                height: circle,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isSelected ? colors.primary : null,
                  border: isToday && !isSelected ? Border.all(color: colors.primary) : null,
                ),
                child: Text(
                  '${day.day}',
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.visible,
                  style: theme.textTheme.bodyMedium!.copyWith(
                    color: isSelected ? colors.onPrimary : colors.onSurface,
                    fontWeight: isToday || isSelected ? FontWeight.w700 : null,
                  ),
                ),
              ),
              SizedBox(
                height: 9,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  spacing: 3,
                  children: [
                    for (final color in dots)
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
