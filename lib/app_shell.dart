import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'formatting.dart';
import 'outbox_reports.dart';
import 'providers/offline_provider.dart';
import 'providers/outbox_provider.dart';
import 'providers/reminders_provider.dart';
import 'reminders.dart';
import 'widgets/page_column.dart';

class AppShell extends ConsumerWidget {
  const AppShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final late = (ref.watch(upcomingRemindersProvider).value ?? const [])
        .where((item) => item.status == ReminderUrgency.overdue)
        .length;
    return Scaffold(
      body: PageColumn(child: navigationShell),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(border: Border(top: Divider.createBorderSide(context))),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const _ReportsBar(),
            const _OfflineBar(),
            ColoredBox(
              color: Theme.of(context).colorScheme.surfaceContainer,
              child: _AsWideAsPages(
                child: NavigationBar(
                  selectedIndex: navigationShell.currentIndex,
                  onDestinationSelected: (index) => navigationShell.goBranch(
                    index,
                    initialLocation: index == navigationShell.currentIndex,
                  ),
                  destinations: [
                    const NavigationDestination(
                      icon: Icon(Icons.home_outlined),
                      selectedIcon: Icon(Icons.home),
                      label: 'Accueil',
                    ),
                    NavigationDestination(
                      icon: _LateBadge(count: late, child: const Icon(Icons.notifications_outlined)),
                      selectedIcon: _LateBadge(count: late, child: const Icon(Icons.notifications)),
                      label: 'Rappels',
                    ),
                    const NavigationDestination(
                      icon: Icon(Icons.place_outlined),
                      selectedIcon: Icon(Icons.place),
                      label: 'Vétos',
                    ),
                    const NavigationDestination(
                      icon: Icon(Icons.person_outline),
                      selectedIcon: Icon(Icons.person),
                      label: 'Profil',
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Lines up what is around the tabs with the pages, on a computer.
class _AsWideAsPages extends StatelessWidget {
  const _AsWideAsPages({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Center(
    heightFactor: 1,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: PageColumn.maxWidth),
      child: child,
    ),
  );
}

/// Says that what is on screen comes from the phone and how old it is, and what is still to
/// be sent.
class _OfflineBar extends ConsumerWidget {
  const _OfflineBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final copiedAt = ref.watch(copyDateProvider);
    final waiting = ref.watch(waitingProvider);
    if (copiedAt == null && waiting == 0) return const SizedBox.shrink();
    return _Bar(
      icon: copiedAt == null ? Icons.cloud_upload_outlined : Icons.cloud_off_outlined,
      text: [
        if (copiedAt == null)
          waitingLabel(waiting)
        else ...[
          waiting == 0 ? 'Hors ligne' : 'Hors ligne, ${waitingLabel(waiting)}',
          'Carnet du ${withTime(dayMonth(copiedAt), TimeOfDay.fromDateTime(copiedAt))}',
        ],
      ].join('\n'),
      action: 'Réessayer',
      onPressed: () {
        ref.read(outboxProvider).sendAll().ignore();
        refreshEverything(ref.invalidate);
      },
    );
  }
}

/// Says that something noted without a connection didn't go as expected, until it is read.
class _ReportsBar extends ConsumerWidget {
  const _ReportsBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reports = ref.watch(outboxReportsProvider).value ?? const [];
    if (reports.isEmpty) return const SizedBox.shrink();
    return _Bar(
      icon: Icons.error_outline,
      text: reports.length == 1
          ? '1 note prise sans connexion est à vérifier'
          : '${reports.length} notes prises sans connexion sont à vérifier',
      action: 'Voir',
      onPressed: () => _show(context, ref, reports),
      stressed: true,
    );
  }

  static Future<void> _show(BuildContext context, WidgetRef ref, List<String> reports) async {
    final read = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('À vérifier'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 16,
            children: [for (final report in reports) Text(report)],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text("C'est vu"),
          ),
        ],
      ),
    );
    if (read ?? false) await ref.read(outboxReportsProvider.notifier).markAsRead();
  }
}

/// A line above the tabs, on every page.
class _Bar extends StatelessWidget {
  const _Bar({
    required this.icon,
    required this.text,
    required this.action,
    required this.onPressed,
    this.stressed = false,
  });

  final IconData icon;
  final String text;
  final String action;
  final VoidCallback onPressed;

  /// Whether it matters more than the rest of the page.
  final bool stressed;

  @override
  Widget build(BuildContext context) {
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final color = stressed ? colorScheme.onPrimaryContainer : colorScheme.onSurfaceVariant;
    return Semantics(
      container: true,
      liveRegion: true,
      child: Material(
        color: stressed ? colorScheme.primaryContainer : Colors.transparent,
        child: _AsWideAsPages(
          child: Padding(
            padding: const EdgeInsets.only(left: 20, right: 8),
            child: Row(
              spacing: 10,
              children: [
                Icon(icon, size: 18, color: color),
                Expanded(
                  child: Text(text, style: textTheme.bodySmall!.copyWith(color: color)),
                ),
                TextButton(
                  onPressed: onPressed,
                  style: stressed ? TextButton.styleFrom(foregroundColor: color) : null,
                  child: Text(action),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// How many reminders are late, over the tab that lists them.
class _LateBadge extends StatelessWidget {
  const _LateBadge({required this.count, required this.child});

  final int count;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Badge(
      isLabelVisible: count > 0,
      backgroundColor: colors.primary,
      textColor: colors.onPrimary,
      label: Text(
        '$count',
        semanticsLabel: '$count en retard',
        // Enlarged, it would hide the icon under it.
        textScaler: TextScaler.noScaling,
      ),
      child: child,
    );
  }
}
