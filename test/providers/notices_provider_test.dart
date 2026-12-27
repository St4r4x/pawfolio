import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/notices.dart';
import 'package:pawfolio/providers/notices_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  /// The app started again, on the same phone.
  Future<List<String>> restarted() async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notices = await container.read(noticesProvider.future);
    return [for (final kind in NoticeKind.values) notices[kind].label];
  }

  test('the times chosen are kept, the others stay as usual', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    const usual = 'La veille vers 18 h\nLe jour même vers 9 h';
    expect(await restarted(), ['Le jour même vers 9 h', usual]);

    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifier = container.read(noticesProvider.notifier);
    await notifier.change(
      NoticeKind.care,
      const NoticeTimes(dayBefore: TimeOfDay(hour: 19, minute: 5)),
    );
    expect(await restarted(), ['La veille vers 19 h 05', usual]);

    await notifier.change(NoticeKind.appointment, const NoticeTimes());
    expect(await restarted(), ['La veille vers 19 h 05', 'Pas de notification']);
  });

  test('a missed dose is announced again, unless that was turned off', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    // Chosen before there was such a thing.
    SharedPreferences.setMockInitialValues({
      'notices': '{"care": {"day_before": null, "same_day": "07:00"}}',
    });
    Future<NoticeChoices> chosen(Future<void> Function(NoticesNotifier notices) change) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await change(container.read(noticesProvider.notifier));
      return container.read(noticesProvider.future);
    }

    expect((await chosen((_) async {})).repeatsDoses, isTrue);
    await chosen((notices) => notices.repeatDoses(false));
    await chosen(
      (notices) => notices.change(NoticeKind.appointment, const NoticeTimes()),
    );
    // Neither forgets the other.
    expect((await chosen((_) async {})).repeatsDoses, isFalse);
    expect(await restarted(), ['Le jour même vers 7 h', 'Pas de notification']);
  });
}
