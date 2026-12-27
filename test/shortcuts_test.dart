import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/providers/reminders_provider.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/screens/home/widgets/shortcut_listener.dart';
import 'package:pawfolio/shortcuts.dart';

import 'fake_records.dart';

const _rex = Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: 'dog');
const _mia = Pet(id: 'p2', ownerId: 'u1', name: 'Mia', species: 'cat');
final _oscar = Pet(
  id: 'p3',
  ownerId: 'u1',
  name: 'Oscar',
  species: 'bird',
  diedOn: DateTime(2026, 3, 8),
);

void main() {
  group('what Android hands over', () {
    const channel = MethodChannel('pawfolio/shortcuts');

    testWidgets('is what opened the app, then what is chosen while it runs', (tester) async {
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'ready');
        return 'peser';
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final chosen = <Shortcut>[];

      await listenToShortcuts(chosen.add);
      expect(chosen, [Shortcut.peser]);

      for (final name in ['urgence', 'something else']) {
        await messenger.handlePlatformMessage(
          channel.name,
          channel.codec.encodeMethodCall(MethodCall('open', name)),
          null,
        );
      }
      expect(chosen, [Shortcut.peser, Shortcut.urgence]);
    });

    test('has the same names on both sides', () {
      final declared = File('android/app/src/main/res/xml-v26/shortcuts.xml').readAsStringSync();

      expect(
        RegExp(r'pawfolio\.shortcut\.(\w+)"').allMatches(declared).map((it) => it[1]),
        Shortcut.values.map((it) => it.name),
      );
    });

    test('leads to pages that exist, once installed from a browser', () {
      final manifest = jsonDecode(File('web/manifest.json').readAsStringSync()) as Map;
      final router = File('lib/app_router.dart').readAsStringSync();

      for (final shortcut in manifest['shortcuts'] as List) {
        final url = (shortcut as Map)['url'] as String;
        // Relative to the manifest, a bare "#/…" would open the manifest itself.
        expect(url, startsWith('./#/'));
        expect(router, contains("path: '${url.substring(3)}'"));
      }
    });
  });

  Future<ProviderContainer> pump(WidgetTester tester, List<Pet> pets, {Shortcut? first}) async {
    final container = ProviderContainer(
      overrides: [
        petsProvider.overrideWith((ref) async => pets),
        upcomingRemindersProvider.overrideWith((ref) async => <DueItem>[]),
        ...FakeRecords().overrides,
      ],
    );
    addTearDown(container.dispose);
    if (first != null) container.read(shortcutProvider.notifier).set(first);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          routerConfig: GoRouter(
            routes: [
              GoRoute(
                path: '/',
                builder: (_, _) => const ShortcutListener(child: Scaffold(body: Text('Accueil'))),
              ),
              GoRoute(path: '/urgence', builder: (_, _) => const Scaffold(body: Text('Le 3115'))),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('"Urgence" opens its page, above the home screen', (tester) async {
    final container = await pump(tester, [_rex], first: Shortcut.urgence);

    expect(find.text('Le 3115'), findsOneWidget);
    // Only once.
    expect(container.read(shortcutProvider), isNull);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Accueil'), findsOneWidget);
  });

  testWidgets('"Peser" opens the form at once for the only pet still here', (tester) async {
    final container = await pump(tester, [_rex, _oscar]);

    container.read(shortcutProvider.notifier).set(Shortcut.peser);
    await tester.pumpAndSettle();

    expect(find.text('Nouvelle pesée'), findsOneWidget);
  });

  testWidgets('"Peser" asks which pet it is, when there are several', (tester) async {
    final container = await pump(tester, [_rex, _mia, _oscar]);

    container.read(shortcutProvider.notifier).set(Shortcut.peser);
    await tester.pumpAndSettle();
    expect(find.text('Oscar'), findsNothing);
    await tester.tap(find.text('Mia'));
    await tester.pumpAndSettle();
    expect(find.text('Nouvelle pesée'), findsOneWidget);

    // The same again, given up this time.
    Navigator.of(tester.element(find.text('Nouvelle pesée'))).pop();
    await tester.pumpAndSettle();
    container.read(shortcutProvider.notifier).set(Shortcut.peser);
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(200, 10));
    await tester.pumpAndSettle();
    expect(find.text('Nouvelle pesée'), findsNothing);
  });

  testWidgets('"Ajouter" offers every kind of record', (tester) async {
    await pump(tester, [_rex], first: Shortcut.ajouter);

    expect(find.text('Un vaccin'), findsOneWidget);
  });

  testWidgets('without a pet, one comes first', (tester) async {
    await pump(tester, [], first: Shortcut.peser);

    expect(find.text('Nouvel animal'), findsOneWidget);
  });
}
