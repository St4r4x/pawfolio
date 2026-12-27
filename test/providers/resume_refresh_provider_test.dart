import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/providers/clock_provider.dart';
import 'package:pawfolio/providers/pets_provider.dart';
import 'package:pawfolio/providers/resume_refresh_provider.dart';

void main() {
  testWidgets('loads the pets again after a while away, not after a photo', (tester) async {
    var now = DateTime(2026, 12, 25, 9);
    var loads = 0;
    final days = <int>[];
    final container = ProviderContainer(
      overrides: [
        clockProvider.overrideWith((ref) => () => now),
        petsProvider.overrideWith((ref) async {
          loads++;
          return [];
        }),
      ],
    );
    addTearDown(container.dispose);
    container
      ..listen(petsProvider, (_, _) {})
      ..listen(clockProvider, (_, clock) => days.add(clock().day))
      ..listen(resumeRefreshProvider, (_, _) {});
    await tester.pump(const Duration(milliseconds: 1));
    expect(loads, 1);

    Future<void> leaveFor(Duration duration) async {
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      now = now.add(duration);
      for (final state in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump(const Duration(milliseconds: 1));
    }

    await leaveFor(const Duration(seconds: 30));
    expect(loads, 1);
    await leaveFor(const Duration(minutes: 5));
    expect(loads, 2);

    // What shows the day is told that it may be another one.
    await leaveFor(const Duration(days: 1));
    expect(days, [25, 26]);
    expect(loads, 3);
  });
}
