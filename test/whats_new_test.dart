import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/providers/app_version_provider.dart';
import 'package:pawfolio/providers/clock_provider.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/providers/whats_new_provider.dart';
import 'package:pawfolio/screens/home/home_screen.dart';
import 'package:pawfolio/whats_new.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final versions = parseVersions(File('assets/nouveautes.md').readAsStringSync());

  group('assets/nouveautes.md', () {
    test('tells about the version to publish', () {
      final version = RegExp(
        r'^version: *([^+\s]+)',
        multiLine: true,
      ).firstMatch(File('pubspec.yaml').readAsStringSync())![1];
      // Only fixes: the one it fixes will do.
      final (major, minor) = switch (version!.split('.')) {
        final numbers => (numbers[0], numbers[1]),
      };
      expect(versions.map((news) => news.version), contains('$major.$minor.0'));
    });

    test('has every line read, the latest version first', () {
      final lines = File(
        'assets/nouveautes.md',
      ).readAsLinesSync().where((line) => line.trim().isNotEmpty && !line.startsWith('# '));
      expect(versions.expand((version) => version.news), hasLength(lines.length));
      for (final (index, version) in versions.indexed) {
        expect(version.news, isNotEmpty, reason: version.version);
        if (index > 0) {
          expect(compareVersions(version.version, versions[index - 1].version), isNegative);
        }
      }
    });

    test('is cut by CI as the app does', () async {
      final script = RegExp(
        r'run: \|\n\s+(sed -n .+) \\\n',
      ).firstMatch(File('.github/workflows/ci.yml').readAsStringSync())![1]!;
      for (final version in versions) {
        final cut = await Process.run(
          'bash',
          ['-c', script],
          environment: {'NAME': version.version},
        );
        expect(parseNews(cut.stdout as String), version.news, reason: '${cut.stderr}');
      }
    }, testOn: 'linux');
  });

  test('versions are compared number by number', () {
    expect(compareVersions('1.10.0', '1.9.3'), isPositive);
    expect(compareVersions('1.6.0', '1.6.0+165'), isZero);
    expect(compareVersions('1.6', '1.6.1'), isNegative);
  });

  group('after an update', () {
    final now = DateTime(2027, 1, 20);
    final card = find.text('Pawfolio a été mis à jour');

    Future<void> open(
      WidgetTester tester, {
      required String version,
      DateTime? createdAt,
    }) async {
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            petsProvider.overrideWith((ref) async => <Pet>[]),
            appVersionProvider.overrideWith((ref) async => version),
            accountCreatedAtProvider.overrideWith((ref) => Stream.value(createdAt)),
            clockProvider.overrideWithValue(() => now),
          ],
          child: const MaterialApp(home: HomeScreen()),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('the home screen says what is new, once', (tester) async {
      SharedPreferences.setMockInitialValues({'last_version_read': '1.5.0'});
      await open(tester, version: '1.5.0');
      expect(card, findsNothing);

      await open(tester, version: '1.6.0');
      await tester.tap(card);
      await tester.pumpAndSettle();
      expect(find.text('Version 1.6.0'), findsOneWidget);
      // Already read.
      expect(find.text('Version 1.5.0'), findsNothing);
      await tester.tap(find.text("C'est vu"));
      await tester.pumpAndSettle();
      expect(card, findsNothing);

      await open(tester, version: '1.6.0');
      expect(card, findsNothing);
    });

    testWidgets('the card can be closed without reading', (tester) async {
      SharedPreferences.setMockInitialValues({'last_version_read': '1.4.0'});
      await open(tester, version: '1.6.0');
      await tester.tap(find.byTooltip('Fermer'));
      await tester.pumpAndSettle();
      expect(card, findsNothing);
      await open(tester, version: '1.6.0');
      expect(card, findsNothing);
    });

    testWidgets('a new account has nothing to catch up on', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await open(tester, version: '1.5.0', createdAt: now.subtract(const Duration(days: 1)));
      expect(card, findsNothing);
      // The next one is new for them too.
      await open(tester, version: '1.6.0', createdAt: now.subtract(const Duration(days: 30)));
      expect(card, findsOneWidget);
    });

    testWidgets('someone who had the app before is told about this version only', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await open(tester, version: '1.6.0', createdAt: now.subtract(const Duration(days: 30)));
      await tester.tap(card);
      await tester.pumpAndSettle();
      expect(find.text('Version 1.6.0'), findsOneWidget);
      expect(find.text('Version 1.5.0'), findsNothing);
    });
  });
}
