import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'formatting.dart';
import 'providers/offline_provider.dart';
import 'providers/reminders_provider.dart';
import 'reminders.dart';

class AppShell extends ConsumerWidget {
  const AppShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final late = (ref.watch(upcomingRemindersProvider).value ?? const [])
        .where((item) => item.status == ReminderUrgency.overdue)
        .length;
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(border: Border(top: Divider.createBorderSide(context))),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (ref.watch(copyDateProvider) case final copiedAt?) _OfflineBar(copiedAt),
            NavigationBar(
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
          ],
        ),
      ),
    );
  }
}

/// Says that what is on screen comes from the phone, and how old it is.
class _OfflineBar extends ConsumerWidget {
  const _OfflineBar(this.copiedAt);

  final DateTime copiedAt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onSurfaceVariant;
    return Semantics(
      container: true,
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.only(left: 20, right: 8),
        child: Row(
          spacing: 10,
          children: [
            Icon(Icons.cloud_off_outlined, size: 18, color: color),
            Expanded(
              child: Text(
                'Hors ligne\nCarnet du ${withTime(dayMonth(copiedAt), TimeOfDay.fromDateTime(copiedAt))}',
                style: theme.textTheme.bodySmall!.copyWith(color: color),
              ),
            ),
            TextButton(
              onPressed: () => refreshEverything(ref.invalidate),
              child: const Text('Réessayer'),
            ),
          ],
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
