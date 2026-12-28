import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pawfolio/app_router.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/models/sitter_sheet.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/providers/reminders_provider.dart';
import 'package:pawfolio/providers/sittings_provider.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/screens/emergency/poison_screen.dart';
import 'package:pawfolio/screens/foods/foods_screen.dart';
import 'package:pawfolio/screens/home/home_screen.dart';
import 'package:pawfolio/screens/pet_detail/pet_detail_screen.dart';
import 'package:pawfolio/screens/profile/profile_screen.dart';
import 'package:pawfolio/screens/records/vaccinations_screen.dart';
import 'package:pawfolio/screens/sitter/sitter_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'fake_records.dart';
import 'fake_sittings.dart';
import 'offline_session.dart';

void main() {
  setUpAll(startOffline);

  Future<GoRouter> open(WidgetTester tester, String location) async {
    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        ...FakeRecords().overrides,
        petsProvider.overrideWith(
          (ref) async => const [Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: 'dog')],
        ),
        upcomingRemindersProvider.overrideWith((ref) async => <DueItem>[]),
        sitterRepositoryProvider.overrideWithValue(
          FakeSitter({
            'abc': SitterSheet(
              sitter: 'Léa',
              from: DateTime(2020),
              until: DateTime(2099),
              pets: const [
                PetInCare(pet: Pet(id: 'p1', ownerId: '', name: 'Rex', species: 'dog')),
              ],
            ),
          }),
        ),
      ],
    );
    addTearDown(container.dispose);
    final router = container.read(appRouterProvider)..go(location);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    return router;
  }

  /// Lets every timer of the app run out.
  Future<void> close(WidgetTester tester) async {
    Supabase.instance.client.auth.stopAutoRefresh();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 1));
  }

  testWidgets('a page opened from its address leads back to where it belongs', (tester) async {
    await open(tester, '/pets/p1/vaccins');
    expect(find.byType(VaccinationsScreen), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(VaccinationsScreen), findsNothing);
    expect(find.byType(PetDetailScreen), findsOneWidget);

    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    expect(find.byType(PetDetailScreen), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
    await close(tester);
  });

  testWidgets('one of the profile leads back to it', (tester) async {
    await open(tester, '/profile/${profileScreens.keys.first}');
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, 3);
    await close(tester);
  });

  testWidgets('one opened from another leads back to that one', (tester) async {
    final router = await open(tester, '/reminders');
    router.push('/pets/p1/vaccins');
    await tester.pumpAndSettle();
    expect(find.byType(VaccinationsScreen), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(PetDetailScreen), findsNothing);
    expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, 1);
    await close(tester);
  });

  testWidgets('a page opened from the link of a stay never leads to those of an account', (
    tester,
  ) async {
    await open(tester, '/garde/abc/poison');
    await tester.scrollUntilVisible(find.text('Peut-il en manger ?'), 100);
    await tester.tap(find.text('Peut-il en manger ?'));
    await tester.pumpAndSettle();
    expect(find.byType(FoodsScreen), findsOneWidget);

    await tester.tap(find.text('Il en a déjà avalé ?'));
    await tester.pumpAndSettle();
    expect(find.byType(PoisonScreen), findsOneWidget);

    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
    }
    expect(find.byType(SitterScreen), findsOneWidget);
    expect(find.byTooltip('Back'), findsNothing);
    await close(tester);
  });

  testWidgets('the shortcuts of the icon lead to pages that exist, in a browser', (tester) async {
    final router = await open(tester, '/');
    final manifest = jsonDecode(File('web/manifest.json').readAsStringSync()) as Map;
    for (final shortcut in manifest['shortcuts'] as List) {
      final url = (shortcut as Map)['url'] as String;
      // Relative to the manifest, a bare "#/…" would open the manifest itself.
      expect(url, startsWith('./#/'));
      expect(router.configuration.findMatch(Uri.parse(url.substring(3))).isError, isFalse);
    }
    await close(tester);
  });
}
