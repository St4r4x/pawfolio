import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pawfolio/app_shell.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/providers/reminders_provider.dart';
import 'package:pawfolio/screens/home/home_screen.dart';
import 'package:pawfolio/screens/pet_detail/pet_detail_screen.dart';
import 'package:pawfolio/screens/reminders/reminders_screen.dart';

import '../due_item.dart';
import '../fake_records.dart';

void main() {
  /// The tabs and a pet's page, as they are linked in the app.
  Future<void> pumpTabs(WidgetTester tester) async {
    final router = GoRouter(
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (_, _, shell) => AppShell(navigationShell: shell),
          branches: [
            for (final (path, screen) in [
              ('/', const HomeScreen()),
              ('/reminders', const RemindersScreen()),
            ])
              StatefulShellBranch(routes: [GoRoute(path: path, builder: (_, _) => screen)]),
            // The tab bar has four tabs.
            for (final path in ['/vets', '/profile'])
              StatefulShellBranch(
                routes: [GoRoute(path: path, builder: (_, _) => const SizedBox())],
              ),
          ],
        ),
        GoRoute(path: '/pets/:id', builder: (_, _) => const PetDetailScreen(petId: 'p1')),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          petsProvider.overrideWith(
            (ref) async => [const Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: 'dog')],
          ),
          upcomingRemindersProvider.overrideWith((ref) async => [dueItem('Rage', inDays(-3))]),
          ...FakeRecords().overrides,
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// On its way, a portrait is drawn above both pages rather than inside one.
  bool isPortraitFlying() => find
      .byType(SvgPicture)
      .evaluate()
      .any(
        (drawing) =>
            drawing.findAncestorWidgetOfExactType<Hero>() == null &&
            drawing.findAncestorWidgetOfExactType<CircleAvatar>() == null,
      );

  Future<void> tapAndStopHalfway(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('the portrait flies from its card to the page, and back', (tester) async {
    await pumpTabs(tester);
    await tapAndStopHalfway(tester, find.text('Rex'));
    expect(isPortraitFlying(), isTrue);
    await tester.pumpAndSettle();
    expect(isPortraitFlying(), isFalse);

    await tapAndStopHalfway(tester, find.byTooltip('Retour'));
    expect(isPortraitFlying(), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('Mes animaux'), findsOneWidget);
  });

  testWidgets('opened from the Rappels tab, the page does not borrow the hidden card', (
    tester,
  ) async {
    await pumpTabs(tester);
    await tester.tap(find.text('Rappels'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rage'));
    await tester.pumpAndSettle();
    await tapAndStopHalfway(tester, find.text('Voir Rex'));
    expect(isPortraitFlying(), isFalse);
    await tester.pumpAndSettle();
    expect(find.byType(PetDetailScreen), findsOneWidget);

    await tapAndStopHalfway(tester, find.byTooltip('Retour'));
    expect(isPortraitFlying(), isFalse);
    await tester.pumpAndSettle();
  });
}
