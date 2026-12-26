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
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final day = DateTime(2026, 12, 24);
  const cat = {(species: 'cat', stage: null)};
  final today = tipOfTheDay(day, cat);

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
        final expected = tip == today || (tip.theme == theme && tip.suits(cat));
        expect(find.text(tip.title), expected ? findsOneWidget : findsNothing, reason: tip.title);
      }
    }
  });

  testWidgets('a tip can be kept, and found again', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view
      ..physicalSize = const Size(400, 4000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Future<void> open() async {
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            petsProvider.overrideWith((ref) async => <Pet>[]),
            clockProvider.overrideWithValue(() => day),
          ],
          child: const MaterialApp(home: TipsScreen()),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> tap(Finder finder) async {
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await open();
    final favorites = find.widgetWithText(ChoiceChip, 'Favoris');
    expect(favorites, findsNothing);
    final kept = tips.firstWhere(
      (tip) => tip.theme == TipTheme.travel && tip != tipOfTheDay(day, const {}),
    );
    await tap(find.widgetWithText(ChoiceChip, 'Voyage'));
    await tap(find.byTooltip('Garder « ${kept.title} » en favori'));

    // Still there the next time.
    await open();
    await tap(find.widgetWithText(ChoiceChip, 'Alimentation'));
    expect(find.text(kept.title), findsNothing);
    await tap(favorites);
    expect(find.text(kept.title), findsOneWidget);

    await tap(find.byTooltip('Retirer « ${kept.title} » des favoris'));
    expect(find.textContaining('Touche le cœur'), findsOneWidget);
  });

  testWidgets('a puppy has its own page of tips', (tester) async {
    tester.view
      ..physicalSize = const Size(400, 6000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Future<void> open(DateTime birthDate) async {
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            petsProvider.overrideWith(
              (ref) async => [
                Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: 'dog', birthDate: birthDate),
              ],
            ),
            clockProvider.overrideWithValue(() => day),
          ],
          child: const MaterialApp(home: TipsScreen()),
        ),
      );
      await tester.pumpAndSettle();
    }

    await open(DateTime(2020));
    expect(find.widgetWithText(ChoiceChip, 'Chiot'), findsNothing);
    expect(find.widgetWithText(ChoiceChip, 'Senior'), findsNothing);

    await open(DateTime(2026, 9, 1));
    await tester.tap(find.widgetWithText(ChoiceChip, 'Chiot'));
    await tester.pumpAndSettle();
    const puppy = {(species: 'dog', stage: LifeStage.young)};
    final shown = tipOfTheDay(day, puppy);
    for (final tip in tips) {
      final expected = tip == shown || (tip.stage != null && tip.suits(puppy));
      expect(find.text(tip.title), expected ? findsOneWidget : findsNothing, reason: tip.title);
    }
  });
}
