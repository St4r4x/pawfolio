import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/main.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'offline_session.dart';

void main() {
  setUpAll(startOffline);

  testWidgets('without a copy, says so within seconds', (tester) async {
    final container = pawfolioContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const PawfolioApp()),
    );
    for (var second = 0; second < 20; second++) {
      await tester.pump(const Duration(seconds: 1));
    }

    expect(find.textContaining('Impossible de contacter le serveur'), findsOneWidget);
    expect(find.text('Réessayer'), findsOneWidget);

    Supabase.instance.client.auth.stopAutoRefresh();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 1));
  });
}
