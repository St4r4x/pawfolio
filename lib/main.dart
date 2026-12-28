import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app_router.dart';
import 'browser.dart';
import 'notifications/notice_tap.dart';
import 'notifications/reminder_scheduler.dart';
import 'providers/calendar_feed_provider.dart';
import 'providers/notices_provider.dart';
import 'providers/offline_provider.dart';
import 'providers/outbox_provider.dart';
import 'providers/problems_provider.dart';
import 'providers/push_provider.dart';
import 'providers/reminder_sync_provider.dart';
import 'providers/reminders_widget_provider.dart';
import 'providers/resume_refresh_provider.dart';
import 'providers/theme_mode_provider.dart';
import 'providers/closed_app_provider.dart';
import 'shortcuts.dart';
import 'supabase_config.dart';
import 'theme.dart';
import 'widgets/notices_question.dart';

/// In a zone of its own: a browser doesn't tell Flutter about the errors nobody caught.
void main() => runZonedGuarded(
  _start,
  (error, stack) => FlutterError.reportError(
    FlutterErrorDetails(exception: error, stack: stack, library: 'Pawfolio'),
  ),
);

Future<void> _start() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(
      ['Manrope'],
      await rootBundle.loadString('assets/fonts/OFL.txt'),
    );
    if (kIsWeb) {
      yield const LicenseEntryWithLineBreaks(
        ['Mediabunny'],
        'Mozilla Public License 2.0, https://mozilla.org/MPL/2.0/\n\n'
        'https://github.com/Vanilagy/mediabunny',
      );
    }
  });
  final container = await _connect();
  if (container.read(browserProvider) == null) {
    void open(NoticeTap? tap) {
      container.read(appRouterProvider).go('/reminders');
      container.read(noticeTapProvider.notifier).set(tap);
    }

    await container.read(reminderSchedulerProvider).init(onOpened: open);
    await container
        .read(remindersWidgetProvider)
        .listen(
          onTick: (subject) => tickFromWidget(container, subject),
          onCheck: () => checkOnHousehold(container),
          onOpen: (subject) =>
              open(NoticeTap.parse(action: NoticeAction.done.name, payload: subject)),
        );
    await listenToShortcuts((shortcut) {
      // Above the home screen, which is where going back leads.
      container.read(appRouterProvider).go('/');
      container.read(shortcutProvider.notifier).set(shortcut);
    });
  }
  runApp(UncontrolledProviderScope(container: container, child: const PawfolioApp()));
}

/// What ClosedApp.kt starts while the app is closed, for a button of the widget or for a
/// check: the app, without a screen, until it has answered.
@pragma('vm:entry-point')
Future<void> closedAppMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  final container = await _connect();
  await container.read(reminderSchedulerProvider).init(onOpened: (_) {});
  await container
      .read(remindersWidgetProvider)
      .listen(
        onTick: (subject) => tickFromWidget(container, subject),
        onCheck: () => checkOnHousehold(container),
      );
}

Future<ProviderContainer> _connect() async {
  assert(SupabaseConfig.url.isNotEmpty, 'SUPABASE_URL must be passed via --dart-define');
  assert(SupabaseConfig.anonKey.isNotEmpty, 'SUPABASE_ANON_KEY must be passed via --dart-define');
  await Supabase.initialize(url: SupabaseConfig.url, anonKey: SupabaseConfig.anonKey);
  final container = pawfolioContainer();
  if (kReleaseMode) recordProblems(container.read(problemRecorderProvider));
  return container;
}

/// What the app holds. When something can't be loaded, the page says so and
/// offers to try again. Riverpod would first try ten more times by itself, after
/// Supabase's own attempts: minutes of loading without a connection.
ProviderContainer pawfolioContainer() => ProviderContainer(retry: (_, _) => null);

class PawfolioApp extends ConsumerWidget {
  const PawfolioApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(themeModeProvider);
    ref.watch(reminderSyncProvider);
    ref.listen(noticesQuestionProvider, (_, asked) {
      if (asked) askAboutNotices(ref);
    });
    ref.watch(calendarSyncProvider);
    ref.watch(pushSyncProvider);
    ref.watch(resumeRefreshProvider);
    ref.watch(offlineRecordsProvider);
    ref.watch(outboxRetryProvider);
    return MaterialApp.router(
      title: 'Pawfolio',
      theme: pawfolioTheme,
      darkTheme: pawfolioDarkTheme,
      themeMode: themeMode,
      routerConfig: router,
      // The app speaks French only, so its calendars and system labels do too,
      // whatever the phone's language.
      locale: const Locale('fr'),
      supportedLocales: const [Locale('fr')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      // For the pages without a bar of their own, such as the home screen: Android keeps
      // the icons of the last page that chose them, white ones over a photo among others.
      builder: (context, child) {
        final dark = Theme.of(context).brightness == Brightness.dark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
            // iOS names the brightness of what is behind the icons.
            statusBarBrightness: dark ? Brightness.dark : Brightness.light,
          ),
          child: child!,
        );
      },
    );
  }
}
