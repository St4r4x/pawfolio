import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pawfolio/app_shell.dart';
import 'package:pawfolio/providers/current_user_id_provider.dart';
import 'package:pawfolio/providers/offline_provider.dart';
import 'package:pawfolio/providers/outbox_provider.dart';
import 'package:pawfolio/providers/reminders_provider.dart';
import 'package:pawfolio/reminders.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'due_item.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  GoRouter buildTestRouter() => GoRouter(
        initialLocation: '/',
        routes: [
          StatefulShellRoute.indexedStack(
            builder: (context, state, navigationShell) =>
                AppShell(navigationShell: navigationShell),
            branches: [
              StatefulShellBranch(
                routes: [GoRoute(path: '/', builder: (context, state) => const Text('Home body'))],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(path: '/reminders', builder: (context, state) => const Text('Reminders body')),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(path: '/vets', builder: (context, state) => const Text('Vets body')),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(path: '/profile', builder: (context, state) => const Text('Profile body')),
                ],
              ),
            ],
          ),
          GoRoute(
            path: '/pets/:id',
            builder: (context, state) => Text('Detail: ${state.pathParameters['id']}'),
          ),
        ],
      );

  Future<void> pumpShell(
    WidgetTester tester,
    GoRouter router, [
    List<DueItem> reminders = const [],
  ]) => tester.pumpWidget(
    ProviderScope(
      overrides: [
        upcomingRemindersProvider.overrideWith((ref) async => reminders),
        currentUserIdProvider.overrideWith((ref) => Stream.value('u1')),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );

  testWidgets('switches branches when tapping nav destinations', (tester) async {
    await pumpShell(tester, buildTestRouter());
    await tester.pumpAndSettle();

    expect(find.text('Home body'), findsOneWidget);

    await tester.tap(find.text('Rappels'));
    await tester.pumpAndSettle();
    expect(find.text('Reminders body'), findsOneWidget);

    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    expect(find.text('Profile body'), findsOneWidget);
  });

  testWidgets('pushing a pet detail route covers the bottom nav', (tester) async {
    final router = buildTestRouter();
    await pumpShell(tester, router);
    await tester.pumpAndSettle();

    router.push('/pets/1');
    await tester.pumpAndSettle();

    expect(find.text('Detail: 1'), findsOneWidget);
    expect(find.text('Rappels'), findsNothing);
  });

  testWidgets('the Rappels tab counts what is late, and only that', (tester) async {
    await pumpShell(tester, buildTestRouter(), [
      dueItem('Rage', inDays(-3)),
      dueItem('Typhus', inDays(-1)),
      dueItem('Milbemax', inDays(0)),
    ]);
    await tester.pumpAndSettle();

    expect(find.text('2'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('2 en retard')), findsOneWidget);
  });

  testWidgets('says what is still to be sent', (tester) async {
    await pumpShell(tester, buildTestRouter());
    await tester.pumpAndSettle();
    expect(find.text('Réessayer'), findsNothing);

    final container = ProviderScope.containerOf(tester.element(find.text('Home body')));
    // One change: the shell wants no timer, which the app's root widget sets.
    container.read(waitingProvider.notifier).report(1);
    await tester.pump();
    expect(find.text('1 note à envoyer'), findsOneWidget);

    container.read(waitingProvider.notifier).report(3);
    container.read(copyDateProvider.notifier).report(DateTime(2026, 12, 26, 14, 5));
    await tester.pump();
    expect(
      find.text('Hors ligne, 3 notes à envoyer\nCarnet du 26 déc. à 14 h 05'),
      findsOneWidget,
    );
  });

  testWidgets('what did not go as expected stays until it is read', (tester) async {
    SharedPreferences.setMockInitialValues({
      'outbox_reports/u1': ['Pesée, pour Rex : non.', 'Ration, pour Mia : non.'],
    });
    await pumpShell(tester, buildTestRouter());
    await tester.pumpAndSettle();
    expect(find.text('2 notes prises sans connexion sont à vérifier'), findsOneWidget);

    await tester.tap(find.text('Voir'));
    await tester.pumpAndSettle();
    expect(find.text('Pesée, pour Rex : non.'), findsOneWidget);
    // Closed by accident.
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Voir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text("C'est vu"));
    await tester.pumpAndSettle();
    expect(find.text('Voir'), findsNothing);
    expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
  });

  testWidgets('no count when nothing is late', (tester) async {
    await pumpShell(tester, buildTestRouter(), [dueItem('Milbemax', inDays(0))]);
    await tester.pumpAndSettle();

    expect(find.textContaining(RegExp(r'^\d')), findsNothing);
  });
}
