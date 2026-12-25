import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/notifications/reminder_scheduler.dart';
import 'package:pawfolio/providers/notices_provider.dart';
import 'package:pawfolio/widgets/app_form_sheet.dart';
import 'package:pawfolio/widgets/notices_question.dart';
import 'package:pawfolio/widgets/ready_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeScheduler extends Fake implements ReminderScheduler {
  bool isAllowed = false;

  /// What the user answers to Android.
  bool accepts = true;
  int asked = 0;
  int settingsOpened = 0;

  @override
  Future<bool> get allowed async => isAllowed;

  @override
  Future<bool> askForPermission() async {
    asked++;
    return isAllowed = accepts;
  }

  @override
  Future<void> openPhoneSettings() async => settingsOpened++;
}

void main() {
  const title = 'On te prévient le moment venu ?';
  late _FakeScheduler scheduler;
  late ProviderContainer container;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    scheduler = _FakeScheduler();
    container = ProviderContainer(
      overrides: [reminderSchedulerProvider.overrideWithValue(scheduler)],
    );
    addTearDown(container.dispose);
  });

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        // As the app's root widget does.
        child: Consumer(
          builder: (context, ref, _) {
            ref.listen(noticesQuestionProvider, (_, asked) {
              if (asked) askAboutNotices(ref);
            });
            return MaterialApp(
              navigatorKey: rootNavigatorKey,
              home: const Scaffold(body: NoticesBlocked()),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> raise(WidgetTester tester) async {
    await container.read(noticesQuestionProvider.notifier).raise();
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  testWidgets('says why before Android asks', (tester) async {
    await pump(tester);
    expect(find.text('Notifications bloquées'), findsOneWidget);

    await raise(tester);
    expect(find.text(title), findsOneWidget);
    expect(scheduler.asked, 0);

    await tap(tester, 'Oui, préviens-moi');
    expect(find.text(title), findsNothing);
    expect(scheduler.asked, 1);
    expect(find.text('Notifications bloquées'), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('leaves Android out of it when the answer is no, and does not insist', (
    tester,
  ) async {
    await pump(tester);
    await raise(tester);
    await tap(tester, 'Pas maintenant');
    expect(scheduler.asked, 0);

    await raise(tester);
    expect(find.text(title), findsNothing);
    // The reminders page still says so.
    expect(find.text('Notifications bloquées'), findsOneWidget);
  });

  testWidgets('waits for the end of what is being filled in', (tester) async {
    await pump(tester);
    showFormSheet(rootNavigatorKey.currentContext!, const Text('Un formulaire')).ignore();
    await tester.pumpAndSettle();
    await raise(tester);
    expect(find.text(title), findsNothing);

    rootNavigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    await raise(tester);
    expect(find.text(title), findsOneWidget);
  });

  testWidgets('leads to the settings once Android no longer asks', (tester) async {
    scheduler.accepts = false;
    await pump(tester);

    await tap(tester, 'Notifications bloquées');
    expect(scheduler.asked, 1);
    expect(find.text('Notifications bloquées'), findsOneWidget);
    await tap(tester, 'Réglages');
    expect(scheduler.settingsOpened, 1);
  });
}
