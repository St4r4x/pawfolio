import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:pawfolio/browser.dart';
import 'package:pawfolio/google_accounts.dart';
import 'package:pawfolio/models/pet_document.dart';
import 'package:pawfolio/models/vet_visit.dart';
import 'package:pawfolio/notices.dart';
import 'package:pawfolio/providers/app_version_provider.dart';
import 'package:pawfolio/providers/calendar_feed_provider.dart';
import 'package:pawfolio/providers/current_user_id_provider.dart';
import 'package:pawfolio/providers/documents_provider.dart';
import 'package:pawfolio/providers/favorite_vets_provider.dart';
import 'package:pawfolio/providers/link_opener_provider.dart';
import 'package:pawfolio/providers/location_provider.dart';
import 'package:pawfolio/providers/notices_provider.dart';
import 'package:pawfolio/providers/offline_provider.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/providers/push_provider.dart';
import 'package:pawfolio/providers/reminders_provider.dart';
import 'package:pawfolio/push_device.dart';
import 'package:pawfolio/reminders.dart';
import 'package:pawfolio/repositories/documents_repository.dart';
import 'package:pawfolio/screens/auth/login_screen.dart';
import 'package:pawfolio/screens/profile/widgets/notices_section.dart';
import 'package:pawfolio/screens/records/treatment_form.dart';
import 'package:pawfolio/screens/records/vet_visit_form.dart';
import 'package:pawfolio/widgets/document_tile.dart';
import 'package:pawfolio/widgets/ready_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import 'due_item.dart';
import 'fake_calendar.dart';
import 'fake_push.dart';

// What changes for those who open Pawfolio in a browser, on an iPhone most of the time.

final _address = Uri.parse('https://pawfolio.example/app/');
final _safari = Browser(address: _address, isApple: true);
final _icon = Browser(address: _address, isApple: true, isOnHomeScreen: true);

class _Launcher extends UrlLauncherPlatform {
  final opened = <(String, String?)>[];

  @override
  final linkDelegate = null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    opened.add((url, options.webOnlyWindowName));
    return true;
  }
}

class _Links extends Fake implements DocumentsRepository {
  @override
  Future<Uri> link(String path) async => Uri.parse('https://files.example/$path');

  @override
  Future<Uint8List?> kept(String path) async => Uint8List(3);
}

class _BrowserPosition extends GeolocatorPlatform {
  _BrowserPosition(this.answer);

  final Object answer;

  @override
  Future<Position> getCurrentPosition({LocationSettings? locationSettings}) async =>
      answer is Position ? answer as Position : throw answer;
}

class _PrivateTab extends FakePush {
  _PrivateTab() : super(permission: PushPermission.granted);

  @override
  Future<PushAddress?> address() => throw TimeoutException('no worker');
}

void main() {
  late FakeCalendar calendar;
  late FakePush push;
  late List<DueItem> reminders;
  late List<Uri> opened;
  String? userId;

  setUp(() {
    userId = 'u1';
    SharedPreferences.setMockInitialValues({});
    calendar = FakeCalendar();
    // As before iOS 16.4.
    push = FakePush()..isSupported = false;
    reminders = [dueItem('Rage', DateTime(2030))];
    opened = [];
  });

  List<Override> overrides(Browser? browser) => [
    browserProvider.overrideWithValue(browser),
    calendarRepositoryProvider.overrideWithValue(calendar),
    pushDeviceProvider.overrideWithValue(push),
    pushRepositoryProvider.overrideWithValue(push),
    currentUserIdProvider.overrideWith((ref) => Stream.value(userId)),
    upcomingRemindersProvider.overrideWith((ref) async => [...reminders]),
    linkOpenerProvider.overrideWithValue((link) async => opened.add(link)),
    favoriteVetsProvider.overrideWith((ref) async => const []),
    petsProvider.overrideWith((ref) async => const []),
    documentsProvider.overrideWith((ref, _) async => const []),
  ];

  ProviderContainer containerIn(Browser? browser) {
    final container = ProviderContainer(overrides: overrides(browser));
    addTearDown(container.dispose);
    return container;
  }

  Future<void> show(WidgetTester tester, Browser? browser, Widget child) async {
    tester.view
      ..physicalSize = const Size(780, 2400)
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides(browser),
        child: MaterialApp(home: Scaffold(body: SingleChildScrollView(child: child))),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('installing on the home screen', () {
    final hint = find.text('Installe Pawfolio');

    for (final (where, browser, isTold) in [
      ('in Safari', _safari, true),
      ('from the icon', _icon, false),
      ('in another browser', Browser(address: _address), false),
      ('in the Android app', null, false),
    ]) {
      testWidgets('is explained $where: $isTold', (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: overrides(browser),
            child: const MaterialApp(home: LoginScreen()),
          ),
        );
        await tester.pump();

        expect(hint, isTold ? findsOneWidget : findsNothing);
      });
    }
  });

  group('the calendar', () {
    testWidgets('starts from the profile, then opens on the phone', (tester) async {
      await show(tester, _icon, const NoticesSection());
      await tester.tap(find.text('Recevoir les rappels'));
      await tester.pumpAndSettle();

      expect(calendar.feeds.single, contains('SUMMARY:Rex : Rage'));

      await tester.tap(find.text('Ajouter à mon calendrier'));
      await tester.pumpAndSettle();
      expect(opened, [Uri.parse('webcal://pawfolio.example/u1/secret.ics')]);
    });

    testWidgets('has a link for the other calendars', (tester) async {
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (
        call,
      ) async {
        if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String;
        return null;
      });
      calendar.path = 'u1/secret.ics';
      await show(tester, _icon, const NoticesSection());
      await tester.tap(find.text('Rappels dans ton calendrier'));
      await tester.pumpAndSettle();
      // Not started twice.
      expect(calendar.feeds, isEmpty);

      await tester.tap(find.text('Copier le lien'));
      await tester.pumpAndSettle();
      expect(copied, 'https://pawfolio.example/u1/secret.ics');
      expect(find.text('Lien copié'), findsOneWidget);
    });

    testWidgets('stops when asked to', (tester) async {
      calendar.path = 'u1/secret.ics';
      await show(tester, _icon, const NoticesSection());
      await tester.tap(find.text('Rappels dans ton calendrier'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Arrêter'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Arrêter').last);
      await tester.pumpAndSettle();

      expect(calendar.path, isNull);
      expect(find.text('Recevoir les rappels'), findsOneWidget);
    });

    testWidgets('does not take the place of notifications on Android', (tester) async {
      await show(tester, null, const NoticesSection());

      expect(find.text('Recevoir les rappels'), findsNothing);
    });

    test('follows the reminders', () async {
      calendar.path = 'u1/secret.ics';
      final container = containerIn(_icon)..listen(calendarSyncProvider, (_, _) {});
      await pumpEventQueue();
      expect(calendar.feeds, hasLength(1));

      reminders.add(dueItem('Milbemax', DateTime(2031), recordId: 't1'));
      container.invalidate(upcomingRemindersProvider);
      await pumpEventQueue();
      expect(calendar.feeds, hasLength(2));
      expect(calendar.feeds.last, contains('SUMMARY:Rex : Milbemax'));
    });

    test('is not written as long as nobody asked for it', () async {
      containerIn(_icon).listen(calendarSyncProvider, (_, _) {});
      await pumpEventQueue();
      expect(calendar.feeds, isEmpty);
    });

    test('is offered once there is a reminder, until it is refused or accepted', () async {
      reminders.clear();
      expect(await containerIn(_icon).read(calendarOfferProvider.future), isFalse);

      reminders.add(dueItem('Rage', DateTime(2030)));
      expect(await containerIn(null).read(calendarOfferProvider.future), isFalse);
      expect(await containerIn(_safari).read(calendarOfferProvider.future), isFalse);
      final container = containerIn(_icon);
      expect(await container.read(calendarOfferProvider.future), isTrue);

      await container.read(calendarOfferProvider.notifier).close();
      expect(await container.read(calendarOfferProvider.future), isFalse);
      expect(await containerIn(_icon).read(calendarOfferProvider.future), isFalse);

      SharedPreferences.setMockInitialValues({});
      calendar.path = 'u1/secret.ics';
      expect(await containerIn(_icon).read(calendarOfferProvider.future), isFalse);
    });
  });

  group('notifications', () {
    setUp(() => push.isSupported = true);

    final tile = find.text('Recevoir les rappels');
    final isOn = find.widgetWithText(SwitchListTile, 'Recevoir les rappels');

    testWidgets('start from the profile, once the user agrees', (tester) async {
      await show(tester, _icon, const NoticesSection());
      await tester.tap(tile);
      await tester.pumpAndSettle();

      // Safari only asks right after the tap: nothing may come before.
      expect(push.calls, ['ask', 'key', 'subscribe k']);
      expect((push.plans.single.first['parts'] as List).single, containsPair('text', 'Rage'));
      expect(tester.widget<SwitchListTile>(isOn).value, isTrue);
      expect(find.textContaining('te préviendra'), findsOneWidget);
    });

    testWidgets('stop when asked to, even without a connection', (tester) async {
      for (final failure in [null, Exception('no network')]) {
        push = FakePush(permission: PushPermission.granted, isOn: true)..failure = failure;
        await tester.pumpWidget(const SizedBox());
        await show(tester, _icon, const NoticesSection());
        await tester.tap(tile);
        await tester.pumpAndSettle();

        expect(await push.address(), isNull);
        expect(push.forgotten, hasLength(failure == null ? 1 : 0));
        expect(tester.widget<SwitchListTile>(isOn).value, isFalse);
      }
    });

    testWidgets('say how to get them back once refused', (tester) async {
      push.answer = PushPermission.denied;
      await show(tester, _icon, const NoticesSection());
      await tester.tap(tile);
      await tester.pumpAndSettle();

      expect(find.text('Notifications bloquées'), findsOneWidget);
      expect(isOn, findsNothing);
      expect(find.textContaining("changer d'avis"), findsOneWidget);
      expect(push.calls, ['ask']);
    });

    testWidgets('are not said to be on when nothing would come', (tester) async {
      push.failure = Exception('boom');
      await show(tester, _icon, const NoticesSection());
      await tester.tap(tile);
      await tester.pumpAndSettle();

      expect(await push.address(), isNull);
      expect(tester.widget<SwitchListTile>(isOn).value, isFalse);
      expect(find.text('Une erreur est survenue, réessaie.'), findsOneWidget);
    });

    testWidgets('leave the calendar to those who follow it already', (tester) async {
      calendar.path = 'u1/secret.ics';
      await show(tester, _icon, const NoticesSection());
      expect(tile, findsOneWidget);
      expect(find.text('Rappels dans ton calendrier'), findsOneWidget);
    });

    test('follow the reminders, and the hours chosen', () async {
      push = FakePush(permission: PushPermission.granted, isOn: true);
      final container = containerIn(_icon)..listen(pushSyncProvider, (_, _) {});
      await pumpEventQueue();
      expect(push.plans, hasLength(1));
      expect(container.read(remindersAnnouncedProvider), isTrue);

      reminders.clear();
      container.invalidate(upcomingRemindersProvider);
      await pumpEventQueue();
      expect(push.plans.last, isEmpty);

      reminders.add(dueItem('Rage', DateTime(2030)));
      container.invalidate(upcomingRemindersProvider);
      await pumpEventQueue();
      await container.read(noticesProvider.notifier).change(NoticeKind.care, const NoticeTimes());
      await pumpEventQueue();
      expect(push.plans.last, isEmpty);
    });

    test('plan nothing as long as nobody asked for them, nor on Android', () async {
      containerIn(_icon).listen(pushSyncProvider, (_, _) {});
      push = FakePush(permission: PushPermission.granted, isOn: true);
      containerIn(null).listen(pushSyncProvider, (_, _) {});
      await pumpEventQueue();
      expect(push.plans, isEmpty);
    });

    test('are for whoever is signed in only', () async {
      push = FakePush(permission: PushPermission.granted, isOn: true);
      userId = null;
      final container = containerIn(_icon)..listen(pushProvider, (_, _) {});
      expect(await container.read(pushProvider.future), PushState.off);
      expect(await push.address(), isNull);
    });

    test('leave the calendar where the browser never answers', () async {
      push = _PrivateTab();
      final container = containerIn(_icon)..listen(pushProvider, (_, _) {});
      expect(await container.read(pushProvider.future), PushState.unavailable);
    });

    test('take the place of the calendar on the home page', () async {
      final container = containerIn(_icon);
      expect(await container.read(calendarOfferProvider.future), isTrue);
      await container.read(pushProvider.future);
      await container.read(pushProvider.notifier).start();
      expect(await container.read(calendarOfferProvider.future), isFalse);
    });
  });

  testWidgets('forms leave out what only Android can do', (tester) async {
    final visit = VetVisit(id: 'c1', petId: 'p1', visitDate: DateTime(2030), reason: 'Contrôle');
    final agenda = find.text('Ajouter à mon agenda');
    final notice = find.textContaining('Rappel');
    final scanner = find.byTooltip('Scanner un code-barres');

    await show(tester, null, VetVisitForm(petId: 'p1', existing: visit));
    expect(agenda, findsOneWidget);
    expect(notice, findsOneWidget);
    await show(tester, _icon, VetVisitForm(petId: 'p1', existing: visit));
    expect(agenda, findsNothing);
    // Nothing would announce it, as long as the calendar isn't there.
    expect(notice, findsNothing);

    await tester.pumpWidget(const SizedBox());
    await show(tester, null, const TreatmentForm(petId: 'p1'));
    expect(scanner, findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    calendar.path = 'u1/secret.ics';
    await show(tester, _icon, const TreatmentForm(petId: 'p1'));
    expect(scanner, findsNothing);
    await show(tester, _icon, VetVisitForm(petId: 'p1', existing: visit));
    expect(notice, findsOneWidget);
  });

  testWidgets('a PDF waits for one more tap, which Safari asks for', (tester) async {
    final document = PetDocument(
      id: 'd1',
      petId: 'p1',
      name: 'Ordonnance',
      path: 'p1/d1.pdf',
      mimeType: 'application/pdf',
      createdAt: DateTime(2026),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...overrides(_icon),
          documentsRepositoryProvider.overrideWithValue(_Links()),
        ],
        child: MaterialApp(
          navigatorKey: rootNavigatorKey,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => openDocument(context, document),
              child: const Text('Voir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Voir'));
    await tester.pumpAndSettle();
    expect(find.text('Ordonnance'), findsOneWidget);
    expect(opened, isEmpty);

    await tester.tap(find.text('Ouvrir le PDF'));
    await tester.pumpAndSettle();
    expect(opened, [Uri.parse('https://files.example/p1/d1.pdf')]);
    expect(find.text('Ordonnance'), findsNothing);

    // A link would lead nowhere without a connection: the file itself is handed over.
    ProviderScope.containerOf(tester.element(find.text('Voir')))
        .read(copyDateProvider.notifier)
        .report(DateTime(2026));
    await tester.tap(find.text('Voir'));
    await tester.pumpAndSettle();
    expect(find.text('Ouvrir avec une autre app'), findsOneWidget);
    expect(find.text('Ouvrir le PDF'), findsNothing);
  });

  test('there is no new version to download', () async {
    expect(await containerIn(_icon).read(appUpdateProvider.future), isNull);
  });

  test('Google sends back to the app', () async {
    final launcher = UrlLauncherPlatform.instance = _Launcher();
    TestWidgetsFlutterBinding.ensureInitialized();
    final client = SupabaseClient(
      'https://project.example',
      'key',
      authOptions: const .new(autoRefreshToken: false, authFlowType: .implicit),
    );
    await BrowserGoogleAccounts(client.auth, returnTo: _address).signIn();

    final (url, window) = launcher.opened.single;
    final parameters = Uri.parse(url).queryParameters;
    expect(parameters['provider'], 'google');
    expect(parameters['redirect_to'], 'https://pawfolio.example/app/');
    // The page itself leaves: Safari blocks new ones.
    expect(window, '_self');
  });

  group('the position', () {
    Future<LocationState> find(Object answer) {
      GeolocatorPlatform.instance = _BrowserPosition(answer);
      return containerIn(_icon).read(positionFinderProvider)();
    }

    test('is asked to the browser alone, permission included', () async {
      final position = Position(
        latitude: 45,
        longitude: 4.8,
        timestamp: DateTime.now(),
        accuracy: 100,
        altitude: 0,
        altitudeAccuracy: 0,
        heading: 0,
        headingAccuracy: 0,
        speed: 0,
        speedAccuracy: 0,
      );
      expect((await find(position)).position, const LatLng(45, 4.8));
    });

    test('can be refused, or not found', () async {
      expect(
        (await find(const PermissionDeniedException('no'))).status,
        LocationStatus.denied,
      );
      expect((await find(Exception('too long'))).status, LocationStatus.error);
    });
  });
}
