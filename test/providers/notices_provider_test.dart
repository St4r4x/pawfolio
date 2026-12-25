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
    return [for (final kind in NoticeKind.values) notices[kind]!.label];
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
}
