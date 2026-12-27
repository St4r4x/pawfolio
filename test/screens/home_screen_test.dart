import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pawfolio/body_shape.dart';
import 'package:pawfolio/app_installer.dart';
import 'package:pawfolio/app_shell.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/providers/app_version_provider.dart';
import 'package:pawfolio/providers/clock_provider.dart';
import 'package:pawfolio/providers/current_user_id_provider.dart';
import 'package:pawfolio/providers/first_name_provider.dart';
import 'package:pawfolio/providers/link_opener_provider.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/providers/reminders_provider.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/repositories/pets_repository.dart';
import 'package:pawfolio/screens/home/home_screen.dart';
import 'package:pawfolio/screens/reminders/widgets/reminder_tile.dart';
import 'package:pawfolio/widgets/empty_state.dart';
import 'package:pawfolio/widgets/pet_avatar.dart';
import 'package:pawfolio/widgets/status_pill.dart';
import 'package:pawfolio/weights.dart';
import 'package:pawfolio/whats_new.dart';

import '../due_item.dart';

class _SwitchingPetsRepository implements PetsRepository {
  _SwitchingPetsRepository(this.petsPerCall);

  final List<List<Pet>> petsPerCall;
  int _calls = 0;

  @override
  Future<List<Pet>> fetchAll() async {
    final pets = petsPerCall[_calls];
    if (_calls < petsPerCall.length - 1) _calls++;
    return pets;
  }

  @override
  Future<Pet> create(Pet pet) async => pet;

  @override
  Future<Pet> update(Pet pet) async => pet;

  @override
  Future<void> setTargetWeight(String petId, WeightRange? range) async {}

  @override
  Future<void> setWeighing(String petId, WeighingPlan? plan) async {}

  @override
  Future<void> setBodyCheck(String petId, BodyCheck? check) async {}

  @override
  Future<void> postponeWeighing(String petId, DateTime until) async {}

  @override
  Future<void> setDiedOn(String petId, DateTime? date) async {}

  @override
  Future<void> setCare(String petId, PetCare care) async {}

  @override
  Future<void> delete(Pet pet) async {}
}

class _FakeInstaller implements AppInstaller {
  Completer<void> done = Completer();
  late void Function(double) onProgress;
  Uri? asked;

  @override
  Future<void> install(Uri download, {required void Function(double) onProgress}) {
    asked = download;
    this.onProgress = onProgress;
    return done.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('shows the new account\'s pets after switching accounts, not the previous one\'s',
      (tester) async {
    final userIdController = StreamController<String?>();
    addTearDown(userIdController.close);
    final repo = _SwitchingPetsRepository([
      [], // fetched once on first build, before currentUserIdProvider knows any user
      [const Pet(id: '1', ownerId: 'u1', name: 'Rex', species: 'dog')],
      [const Pet(id: '2', ownerId: 'u2', name: 'Mia', species: 'cat')],
    ]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUserIdProvider.overrideWith((ref) => userIdController.stream),
          petsRepositoryProvider.overrideWithValue(repo),
          upcomingRemindersProvider.overrideWith((ref) async => <DueItem>[]),
        ],
        child: const MaterialApp(home: HomeScreen()),
      ),
    );
    userIdController.add('user-a');
    await tester.pumpAndSettle();

    expect(find.text('Rex'), findsOneWidget);
    expect(find.text('Mia'), findsNothing);

    userIdController.add('user-b');
    await tester.pumpAndSettle();

    expect(find.text('Mia'), findsOneWidget);
    expect(find.text('Rex'), findsNothing);
  });

  testWidgets('shows pets returned by petsProvider with an avatar each', (tester) async {
    final pets = [
      const Pet(id: '1', ownerId: 'u1', name: 'Rex', species: 'dog'),
      const Pet(id: '2', ownerId: 'u1', name: 'Mia', species: 'cat'),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [petsProvider.overrideWith((ref) async => pets)],
        child: const MaterialApp(home: HomeScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Rex'), findsOneWidget);
    expect(find.text('Mia'), findsOneWidget);
    expect(find.byType(PetPortrait), findsNWidgets(2));
  });

  testWidgets('shows an illustrated empty state when there are no pets', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [petsProvider.overrideWith((ref) async => <Pet>[])],
        child: const MaterialApp(home: HomeScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Aucun animal pour le moment'), findsOneWidget);
    expect(find.byType(EmptyState), findsOneWidget);
  });

  testWidgets('the status of each pet sums up its reminders', (tester) async {
    final pets = [
      const Pet(id: '1', ownerId: 'u1', name: 'Rex', species: 'dog'),
      const Pet(id: '2', ownerId: 'u1', name: 'Mia', species: 'cat'),
      const Pet(id: '3', ownerId: 'u1', name: 'Noisette', species: 'other'),
      const Pet(id: '4', ownerId: 'u1', name: 'Plume', species: 'other'),
    ];
    final reminders = [
      dueItem('Typhus', inDays(-9), petId: '1'),
      dueItem('Rage', inDays(-3), petId: '1'),
      dueItem('Vermifuge', inDays(2), petId: '2'),
      dueItem('Contrôle', inDays(2), petId: '3', source: ReminderSource.vetVisit),
      dueItem('CHPPiL', inDays(40), petId: '1'),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          petsProvider.overrideWith((ref) async => pets),
          upcomingRemindersProvider.overrideWith((ref) async => reminders),
        ],
        child: const MaterialApp(home: HomeScreen()),
      ),
    );
    await tester.pumpAndSettle();

    Finder pill(String petName) => find.descendant(
      of: find.widgetWithText(Card, petName),
      matching: find.byType(StatusPill, skipOffstage: false),
    );
    expect(tester.widget<StatusPill>(pill('Rex')).label, '2 en retard');
    expect(tester.widget<StatusPill>(pill('Mia')).label, 'À prévoir');
    // An appointment is booked: there is nothing left to do about it.
    expect(tester.widget<StatusPill>(pill('Noisette')).label, 'À jour');
    expect(pill('Plume'), findsNothing);
  });

  testWidgets('"Tout voir" and "Et 2 autres rappels" open the Rappels tab, not a page over the home one', (
    tester,
  ) async {
    final router = GoRouter(
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (_, _, shell) => AppShell(navigationShell: shell),
          branches: [
            for (final (path, screen) in [
              ('/', const HomeScreen()),
              ('/reminders', const Text('Tous les rappels')),
            ])
              StatefulShellBranch(routes: [GoRoute(path: path, builder: (_, _) => screen)]),
          ],
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          petsProvider.overrideWith(
            (ref) async => [const Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: 'dog')],
          ),
          upcomingRemindersProvider.overrideWith(
            (ref) async => [for (var i = 0; i < 5; i++) dueItem('Rage', DateTime.now())],
          ),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    for (final link in ['Tout voir', 'Et 2 autres rappels']) {
      router.go('/');
      await tester.pumpAndSettle();
      await tester.tap(find.text(link));
      await tester.pumpAndSettle();

      expect(find.text('Tous les rappels'), findsOneWidget);
      expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, 1);
    }
  });

  Future<void> pumpHome(WidgetTester tester, List<DueItem> reminders, {String? firstName}) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          petsProvider.overrideWith(
            (ref) async => [const Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: 'dog')],
          ),
          upcomingRemindersProvider.overrideWith((ref) async => reminders),
          firstNameProvider.overrideWith((ref) => Stream.value(firstName)),
          clockProvider.overrideWithValue(() => DateTime(2026, 12, 24)),
        ],
        child: const MaterialApp(home: HomeScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('greets by first name when there is one', (tester) async {
    await pumpHome(tester, [], firstName: 'Camille');
    expect(find.text('Bonjour Camille'), findsOneWidget);
    expect(find.text('Jeudi 24 décembre'), findsOneWidget);
  });

  testWidgets('greets all the same without a first name', (tester) async {
    await pumpHome(tester, []);
    expect(find.text('Bonjour'), findsOneWidget);
  });

  testWidgets('"À faire" keeps to three reminders of this week, and counts the others', (
    tester,
  ) async {
    await pumpHome(tester, [
      dueItem('Rage', inDays(-35)),
      dueItem('Milbemax', inDays(0)),
      dueItem('Contrôle', inDays(2), source: ReminderSource.vetVisit),
      dueItem('Typhus', inDays(4)),
    ]);

    expect(find.byType(ReminderTile), findsNWidgets(3));
    expect(find.text('Typhus'), findsNothing);
    expect(find.text('Et 1 autre rappel'), findsOneWidget);
    // An appointment is only there to be remembered.
    expect(find.text('Fait'), findsNWidgets(2));
    expect(find.text('Modifier'), findsNothing);
  });

  testWidgets('"À faire" leaves out what is due later without counting it', (tester) async {
    await pumpHome(tester, [
      for (final days in [0, 1, 2, 30]) dueItem('Rage', inDays(days)),
    ]);

    expect(find.byType(ReminderTile), findsNWidgets(3));
    expect(find.textContaining('autre'), findsNothing);
  });

  testWidgets('with nothing due this week, says so and gives the next reminder', (tester) async {
    await pumpHome(tester, [dueItem('Rage', DateTime(2099, 1, 12))]);

    expect(find.text('Rien à faire cette semaine'), findsOneWidget);
    expect(find.text('Prochain rappel : Rage (Rex), le 12 janv. 2099.'), findsOneWidget);
  });

  testWidgets('installs a newer version, even without a pet', (tester) async {
    final download = Uri.parse('https://github.com/pawfolio.apk');
    final opened = <Uri>[];
    final installer = _FakeInstaller();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          petsProvider.overrideWith((ref) async => <Pet>[]),
          appUpdateProvider.overrideWith(
            (ref) async => (download: download, about: (version: '', news: const <Novelty>[])),
          ),
          appInstallerProvider.overrideWithValue(installer),
          linkOpenerProvider.overrideWithValue((link) async => opened.add(link)),
        ],
        child: const MaterialApp(home: HomeScreen()),
      ),
    );
    await tester.pumpAndSettle();

    // Nothing is known about it.
    expect(find.text('Voir ce qui change'), findsNothing);
    await tester.tap(find.text('Nouvelle version disponible'));
    await tester.pump();
    installer.onProgress(0.426);
    await tester.pump();
    expect(installer.asked, download);
    expect(find.text('Téléchargement : 42 %'), findsOneWidget);

    // Failed on the way: one more try, or the browser.
    installer.done.completeError(Exception('boom'));
    await tester.pumpAndSettle();
    expect(find.textContaining("L'installation n'a pas abouti."), findsOneWidget);
    await tester.tap(find.text('Télécharger avec le navigateur'));
    expect(opened, [download]);

    installer.done = Completer();
    await tester.tap(find.text('Nouvelle version disponible'));
    await tester.pump();
    expect(find.text('Téléchargement : 0 %'), findsOneWidget);
    installer.done.complete();
    await tester.pumpAndSettle();
    expect(find.textContaining("Touche ici pour l'installer."), findsOneWidget);
  });

  testWidgets('says what a newer version brings before installing it', (tester) async {
    final download = Uri.parse('https://github.com/pawfolio.apk');
    final installer = _FakeInstaller();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          petsProvider.overrideWith((ref) async => <Pet>[]),
          appUpdateProvider.overrideWith(
            (ref) async => (
              download: download,
              about: (version: '1.6.0', news: [(title: 'Un journal', text: 'Note tout.')]),
            ),
          ),
          appInstallerProvider.overrideWithValue(installer),
        ],
        child: const MaterialApp(home: HomeScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Voir ce qui change'));
    await tester.pumpAndSettle();
    expect(find.text('Version 1.6.0'), findsOneWidget);
    expect(find.text('Un journal'), findsOneWidget);
    expect(find.text('Note tout.'), findsOneWidget);

    // Reading is not agreeing to it.
    await tester.tapAt(const Offset(200, 20));
    await tester.pumpAndSettle();
    expect(find.text('Un journal'), findsNothing);
    expect(installer.asked, isNull);

    await tester.tap(find.text('Voir ce qui change'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Installer'));
    await tester.pump();
    expect(installer.asked, download);
  });
}
