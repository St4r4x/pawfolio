import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/app_router.dart';
import 'package:pawfolio/main.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'offline_session.dart';

void main() {
  setUpAll(startOffline);

  testWidgets('asked for before the first frame, the reminders are what opens', (tester) async {
    final container = pawfolioContainer();
    addTearDown(container.dispose);
    // As main does, when a notification started the app.
    container.read(appRouterProvider).go('/reminders');
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const PawfolioApp()),
    );
    await tester.pump(const Duration(seconds: 1));

    expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, 1);

    Supabase.instance.client.auth.stopAutoRefresh();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 1));
  });
}
