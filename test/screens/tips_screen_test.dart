import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pawfolio/data/tips.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/providers/clock_provider.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/providers/reminders_provider.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/screens/home/home_screen.dart';
import 'package:pawfolio/screens/tips/tips_screen.dart';

void main() {
  final day = DateTime(2026, 12, 24);
  final today = tipOfTheDay(day, {'cat'});

  testWidgets('the tip of the day leads from the home screen to all of them', (tester) async {
    tester.view
      ..physicalSize = const Size(400, 4000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const HomeScreen()),
        GoRoute(path: '/conseils', builder: (_, _) => const TipsScreen()),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          petsProvider.overrideWith(
            (ref) async => [const Pet(id: 'p1', ownerId: 'u1', name: 'Mia', species: 'cat')],
          ),
          upcomingRemindersProvider.overrideWith((ref) async => <DueItem>[]),
          clockProvider.overrideWithValue(() => day),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text(today.title));
    await tester.pumpAndSettle();
    expect(find.text(today.text), findsOneWidget);

    for (final theme in TipTheme.values) {
      await tester.tap(find.widgetWithText(ChoiceChip, theme.label));
      await tester.pumpAndSettle();
      for (final tip in tips) {
        final expected = tip == today || (tip.theme == theme && tip.suits({'cat'}));
        expect(find.text(tip.title), expected ? findsOneWidget : findsNothing, reason: tip.title);
      }
    }
  });
}
