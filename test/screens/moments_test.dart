import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pawfolio/models/moment.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/providers/clock_provider.dart';
import 'package:pawfolio/providers/current_user_id_provider.dart';
import 'package:pawfolio/providers/household_provider.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/providers/reminders_provider.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/screens/home/home_screen.dart';
import 'package:pawfolio/screens/moments/moments_screen.dart';

import '../fake_household.dart';
import '../fake_records.dart';

void main() {
  // Late enough for every time below to be over, whatever the time of the test.
  final now = DateTime(2026, 12, 24, 12);
  late FakeRecords records;
  late List<Pet> pets;

  Moment meal(
    String id,
    DateTime at, {
    String by = 'u2',
    String petId = 'p1',
    MomentKind kind = MomentKind.meal,
  }) => Moment(id: id, petId: petId, kind: kind, at: at, by: by);

  setUp(() {
    records = FakeRecords();
    pets = const [
      Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: 'dog'),
      Pet(id: 'p2', ownerId: 'u1', name: 'Mia', species: 'cat'),
    ];
  });

  Future<void> open(WidgetTester tester, {String at = '/pets/p1/repas'}) async {
    tester.view
      ..physicalSize = const Size(400, 1900)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          ...records.overrides,
          clockProvider.overrideWithValue(() => now),
          currentUserIdProvider.overrideWith((ref) => Stream.value('u1')),
          householdRepositoryProvider.overrideWithValue(
            FakeHousehold([
              (userId: 'u1', firstName: 'Camille'),
              (userId: 'u2', firstName: 'Alix'),
            ]),
          ),
          petsProvider.overrideWith((ref) async => pets),
          upcomingRemindersProvider.overrideWith((ref) async => <DueItem>[]),
        ],
        child: MaterialApp.router(
          routerConfig: GoRouter(
            initialLocation: at,
            routes: [
              GoRoute(path: '/', builder: (_, _) => const HomeScreen()),
              GoRoute(
                path: '/pets/:id/repas',
                builder: (_, state) => MomentsScreen(petId: state.pathParameters['id']!),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  testWidgets('noted in one tap, and taken back', (tester) async {
    await open(tester);
    expect(find.text('Rien de noté ces derniers jours'), findsOneWidget);
    await tap(tester, 'Repas');
    final noted = records.moments.rows.single;
    expect((noted.petId, noted.kind, noted.at, noted.by), ('p1', MomentKind.meal, now, 'u1'));
    expect(find.text("Repas de Rex : c'est noté."), findsOneWidget);
    expect(find.text('Par toi'), findsOneWidget);
    expect(find.text('1\u00a0repas'), findsOneWidget);

    await tap(tester, 'Annuler');
    expect(records.moments.rows, isEmpty);
    await tap(tester, 'Sortie');
    expect(records.moments.rows.single.kind, MomentKind.walk);
  });

  testWidgets('asks first when it has just eaten, even if this page did not know', (
    tester,
  ) async {
    await open(tester);
    // On another phone, meanwhile.
    records.moments.rows.add(meal('m1', DateTime(2026, 12, 24, 11, 20)));
    await tap(tester, 'Repas');
    expect(
      find.text('Son dernier repas est noté à 11\u00a0h\u00a020, par Alix. Noter un autre repas ?'),
      findsOneWidget,
    );
    await tap(tester, 'Annuler');
    expect(records.moments.rows, hasLength(1));

    await tester.tap(find.widgetWithText(FilledButton, 'Repas'));
    await tester.pumpAndSettle();
    await tap(tester, 'Noter quand même');
    expect(records.moments.rows, hasLength(2));
    // Nobody worries about a second walk.
    await tap(tester, 'Sortie');
    expect(records.moments.rows, hasLength(3));
  });

  testWidgets('says so when it could not be noted', (tester) async {
    await open(tester);
    records.moments.failure = StateError('down');
    await tap(tester, 'Repas');
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.text("Repas de Rex : c'est noté."), findsNothing);
  });

  testWidgets('is put back at its time, or deleted', (tester) async {
    records = FakeRecords(
      moments: [
        meal('m1', DateTime(2026, 12, 24, 7, 40)),
        meal('m2', DateTime(2026, 12, 23, 19)),
        meal('m3', DateTime(2026, 12, 21, 19)),
      ],
    );
    await open(tester);
    for (final day in ["Aujourd'hui", 'Hier', 'Lundi 21 décembre']) {
      expect(find.text(day), findsOneWidget);
    }
    await tap(tester, '7 h 40');
    expect(find.text('Modifier le repas'), findsOneWidget);
    await tester.tap(find.byTooltip("Plus d'actions"));
    await tester.pumpAndSettle();
    await tap(tester, 'Supprimer ce repas');
    expect([for (final row in records.moments.rows) row.id], ['m2', 'm3']);
    await tap(tester, 'Annuler');
    expect(records.moments.rows, hasLength(3));
  });

  group('on the home screen', () {
    testWidgets('nothing shows until someone uses it', (tester) async {
      await open(tester, at: '/');
      expect(find.text('Repas et sorties'), findsNothing);
      await tester.longPress(find.text('Mia'));
      await tester.pumpAndSettle();
      await tap(tester, 'Noter un repas');
      expect(records.moments.rows.single.petId, 'p2');
      // Only for the pet it is used for: nobody takes a cat out.
      expect(find.text('Repas'), findsOneWidget);
      expect(find.text('Repas à 12\u00a0h, par toi'), findsOneWidget);
      expect(find.byTooltip('Noter un repas de Rex'), findsNothing);
      expect(find.byTooltip('Noter une sortie de Mia'), findsNothing);
    });

    testWidgets('each pet has its last times, and its buttons', (tester) async {
      records = FakeRecords(
        moments: [
          meal('m1', DateTime(2026, 12, 23, 19)),
          meal('m2', DateTime(2026, 12, 24, 8, 10), kind: MomentKind.walk),
          meal('m3', DateTime(2026, 12, 24, 7), petId: 'p2', by: 'u1'),
        ],
      );
      await open(tester, at: '/');
      expect(
        find.text('Repas hier à 19\u00a0h, par Alix\nSortie à 8\u00a0h\u00a010, par Alix'),
        findsOneWidget,
      );
      expect(find.text('Repas à 7\u00a0h, par toi'), findsOneWidget);
      await tester.tap(find.byTooltip('Noter un repas de Rex'));
      await tester.pumpAndSettle();
      expect(find.text('Repas à 12\u00a0h, par toi\nSortie à 8\u00a0h\u00a010, par Alix'), findsOneWidget);
      await tap(tester, 'Repas à 7\u00a0h, par toi');
      expect(find.byType(MomentsScreen), findsOneWidget);
      expect(find.text('Sortie'), findsNothing);
    });

    testWidgets('is one card less when it cannot be loaded', (tester) async {
      records.moments.loadFailure = StateError('down');
      await open(tester, at: '/');
      expect(find.text('Rex'), findsOneWidget);
      expect(find.text('Repas et sorties'), findsNothing);
    });
  });
}
