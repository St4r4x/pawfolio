import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' show ClientException;
import 'package:pawfolio/export/pet_exporter.dart';
import 'package:pawfolio/models/pet.dart';
import 'package:pawfolio/notifications/reminder_scheduler.dart';
import 'package:pawfolio/providers/notices_provider.dart';
import 'package:pawfolio/providers/account_provider.dart';
import 'package:pawfolio/providers/app_version_provider.dart';
import 'package:pawfolio/providers/first_name_provider.dart';
import 'package:pawfolio/providers/household_provider.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/providers/outbox_provider.dart';
import 'package:pawfolio/providers/problems_provider.dart';
import 'package:pawfolio/providers/theme_mode_provider.dart';
import 'package:pawfolio/screens/profile/profile_screen.dart';
import 'package:pawfolio/screens/profile/widgets/notices_section.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import '../fake_account.dart';
import '../fake_household.dart';
import '../fake_problem_reports.dart';

class _FakeScheduler extends Fake implements ReminderScheduler {
  bool isAllowed = true;
  int opened = 0;

  @override
  Future<bool> get allowed async => isAllowed;

  @override
  Future<void> openPhoneSettings() async => opened++;
}

void main() {
  late FakeAccount account;
  late _FakeScheduler scheduler;
  late FakeProblemReports reports;
  var pets = <Pet>[];
  var version = '';
  final exported = <List<Pet>>[];

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    account = FakeAccount();
    scheduler = _FakeScheduler();
    reports = FakeProblemReports();
    pets = [const Pet(id: 'p1', ownerId: 'u1', name: 'Rex', species: 'dog')];
    exported.clear();
    version = '1.2.3';
  });

  Future<ProviderContainer> open(WidgetTester tester, {String? firstName = 'Camille'}) async {
    tester.view
      // Tall enough for the whole page.
      ..physicalSize = const Size(780, 4400)
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      overrides: [
        accountRepositoryProvider.overrideWithValue(account),
        reminderSchedulerProvider.overrideWithValue(scheduler),
        problemReportsRepositoryProvider.overrideWithValue(reports),
        firstNameProvider.overrideWith((ref) => Stream.value(firstName)),
        emailProvider.overrideWith((ref) => Stream.value('camille@example.com')),
        householdRepositoryProvider.overrideWithValue(FakeHousehold()),
        appVersionProvider.overrideWith((ref) async => version),
        petsProvider.overrideWith((ref) async => pets),
        allPetsExporterProvider.overrideWithValue((pets) async => exported.add(pets)),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: ProfileScreen()),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('keeps what each version brought, up to this one', (tester) async {
    version = '1.5.0';
    await open(tester);
    await tester.tap(find.text('Quoi de neuf ?'));
    await tester.pumpAndSettle();
    expect(find.text('Version 1.5.0'), findsOneWidget);
    expect(find.text('Version 1.6.0'), findsNothing);
  });

  testWidgets('says who is signed in, and which version this is', (tester) async {
    await open(tester);

    expect(find.text('Camille'), findsOneWidget);
    expect(find.text('camille@example.com'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Pawfolio 1.2.3'), 100);
    // Hidden until there is a page to open.
    expect(find.text('Politique de confidentialité'), findsNothing);
  });

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  testWidgets('a problem is told in a few words, kept until they are sent', (tester) async {
    await open(tester);
    await tap(tester, 'Signaler un problème');
    await tap(tester, 'Envoyer');
    expect(find.text("Raconte ce qui s'est passé."), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'x' * 4001);
    await tap(tester, 'Envoyer');
    expect(find.text('Ton message est trop long.'), findsOneWidget);

    reports.failure = ClientException('down');
    await tester.enterText(find.byType(TextField), ' Le poids de Rex ne se dessine pas ');
    await tap(tester, 'Envoyer');
    expect(find.textContaining('Impossible de contacter le serveur'), findsOneWidget);

    reports.failure = null;
    await tap(tester, 'Envoyer');
    expect(reports.sent.single.message, 'Le poids de Rex ne se dessine pas');
    expect(reports.sent.single.version, '1.2.3');
    expect(find.text('Merci ! Ton message est bien parti.'), findsOneWidget);
  });

  testWidgets('crashes are no longer told once refused', (tester) async {
    final container = await open(tester);
    expect(await container.read(sendsProblemsProvider.future), isTrue);
    await tap(tester, 'Signaler les plantages');
    expect(container.read(sendsProblemsProvider).value, isFalse);
    expect((await SharedPreferences.getInstance()).getBool('sends_problems'), isFalse);
  });

  testWidgets('signing out asks first', (tester) async {
    await open(tester);
    await tap(tester, 'Se déconnecter');
    await tap(tester, 'Annuler');
    expect(account.calls, isEmpty);

    await tap(tester, 'Se déconnecter');
    await tap(tester, 'Me déconnecter');
    expect(account.calls, ['déconnexion']);
  });

  testWidgets('signing out warns about what is not sent yet, and leaves none of it', (tester) async {
    SharedPreferences.setMockInitialValues({
      'outbox/u1/00000001-a': '{}',
      'outbox_reports/u1': ['Pesée'],
      'autre': 'x',
    });
    final container = await open(tester);
    container.read(waitingProvider.notifier).report(2);
    await tester.pump();
    await tap(tester, 'Se déconnecter');
    expect(find.textContaining('serait perdu : 2 notes à envoyer'), findsOneWidget);
    await tap(tester, 'Me déconnecter');
    expect(account.calls, ['déconnexion']);
    expect((await SharedPreferences.getInstance()).getKeys(), {'autre'});
    expect(container.read(waitingProvider), 0);
  });

  testWidgets('the password can change, once typed twice', (tester) async {
    await open(tester);
    await tap(tester, 'Changer de mot de passe');
    Future<void> submit(String password, String confirmation) async {
      await tester.enterText(find.byType(TextField).first, password);
      await tester.enterText(find.byType(TextField).last, confirmation);
      await tap(tester, 'Enregistrer');
    }

    await submit('court', 'court');
    expect(find.textContaining('doit contenir au moins 6'), findsOneWidget);
    await submit('assez long', 'autre chose');
    expect(find.text('Les mots de passe ne correspondent pas.'), findsOneWidget);
    expect(account.calls, isEmpty);

    account.error = const AuthException(
      'New password should be different from the old password.',
    );
    await submit('assez long', 'assez long');
    expect(find.text("C'est déjà ton mot de passe actuel."), findsOneWidget);

    account.error = null;
    await submit('encore mieux', 'encore mieux');
    expect(account.calls.last, 'mot de passe encore mieux');
    expect(find.text('Ton mot de passe a changé.'), findsOneWidget);
  });

  testWidgets('there is no password to change with Google', (tester) async {
    account.hasPassword = false;
    await open(tester);
    expect(find.text('Changer de mot de passe'), findsNothing);
  });

  testWidgets('everything can be exported at once', (tester) async {
    await open(tester);
    await tap(tester, 'Exporter toutes mes données');
    expect(exported, [pets]);
    expect(find.text('Exporter toutes mes données'), findsOneWidget);
  });

  testWidgets('without a pet, there is nothing to export', (tester) async {
    pets = [];
    await open(tester);
    await tap(tester, 'Exporter toutes mes données');
    expect(exported, isEmpty);
    expect(find.textContaining('aucun animal à exporter'), findsOneWidget);
  });

  testWidgets('selecting Sombre updates themeModeProvider', (tester) async {
    final container = await open(tester);

    await tester.tap(find.text('Sombre'));
    await tester.pumpAndSettle();

    expect(container.read(themeModeProvider), ThemeMode.dark);
  });

  testWidgets('says when the phone announces reminders, and changes it', (tester) async {
    await open(tester);
    Future<void> tap(Finder finder) async {
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Finder summary(String label) =>
        find.descendant(of: find.byType(NoticesSection), matching: find.text(label));
    expect(summary('Le jour même vers 9 h'), findsOneWidget);
    expect(find.text('Notifications bloquées'), findsNothing);

    // One time taken away, the other chosen on the clock, which starts at 18:00.
    await tap(find.text('Vaccins, traitements et pesées'));
    await tap(find.byTooltip("Enlever l'heure"));
    expect(find.text('Pas de notification'), findsNWidgets(2));
    await tap(find.text('Pas de notification').first);
    await tap(find.text('OK'));
    await tap(find.text('Enregistrer'));

    expect(summary('La veille vers 18 h'), findsOneWidget);
    expect(summary('La veille vers 18 h\nLe jour même vers 9 h'), findsOneWidget);
  });

  testWidgets('a missed dose can be announced once only', (tester) async {
    final container = await open(tester);
    bool isOn() => tester
        .widget<SwitchListTile>(find.widgetWithText(SwitchListTile, 'Prise oubliée'))
        .value;
    expect(isOn(), isTrue);

    await tap(tester, 'Prise oubliée');
    expect(isOn(), isFalse);
    expect((await container.read(noticesProvider.future)).repeatsDoses, isFalse);
  });

  testWidgets('warns that an early appointment is announced the day before', (tester) async {
    await open(tester);
    final warning = find.textContaining('la veille au soir');

    await tester.tap(find.text('Rendez-vous'));
    await tester.pumpAndSettle();
    expect(warning, findsNothing);

    await tester.tap(find.byTooltip("Enlever l'heure").first);
    await tester.pumpAndSettle();
    expect(warning, findsOneWidget);
  });

  testWidgets('says that the phone blocks notifications, until it no longer does', (tester) async {
    scheduler.isAllowed = false;
    await open(tester);

    await tester.tap(find.text('Notifications bloquées'));
    expect(scheduler.opened, 1);

    // There and back.
    scheduler.isAllowed = true;
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(find.text('Notifications bloquées'), findsNothing);
  });

  testWidgets('the first name can be added later', (tester) async {
    await open(tester, firstName: null);

    await tester.tap(find.text('Ajoute ton prénom'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Camille');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();

    expect(account.calls, ['prénom Camille']);
    expect(find.text('Enregistrer'), findsNothing);
  });

  testWidgets('deletes the account once confirmed', (tester) async {
    await open(tester);

    await tester.tap(find.text('Supprimer mon compte'));
    await tester.pumpAndSettle();
    expect(find.text('Supprimer ton compte ?'), findsOneWidget);
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(account.calls, isEmpty);

    await tester.tap(find.text('Supprimer mon compte'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Supprimer mon compte'));
    await tester.pumpAndSettle();
    expect(account.calls, ['suppression']);
    expect(find.text('Ton compte a été supprimé.'), findsOneWidget);
  });

  testWidgets('says so when the account could not be deleted', (tester) async {
    account.error = Exception('boom');
    await open(tester);

    await tester.tap(find.text('Supprimer mon compte'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Supprimer mon compte'));
    await tester.pumpAndSettle();

    expect(find.textContaining("Ton compte n'a pas été supprimé."), findsOneWidget);
    expect(find.text('Supprimer mon compte'), findsOneWidget);
  });

  testWidgets('offers the widget where the phone has them', (tester) async {
    const channel = MethodChannel('pawfolio/reminders_widget');
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return true;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null),
    );
    await open(tester);

    await tester.tap(find.text("Rappels sur l'écran d'accueil"));

    expect(calls, ['canAdd', 'add']);
  });
}
