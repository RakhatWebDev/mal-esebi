import 'package:app/domain/models/models.dart';
import 'package:app/ui/common/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late DateTime now;

  ProviderContainer containerAt(DateTime time) {
    now = time;
    return ProviderContainer.test(
      overrides: [clockProvider.overrideWithValue(() => now)],
    );
  }

  // The farm is 5 hours ahead of UTC, wherever the phone is.
  for (final (time, day) in [
    (DateTime.utc(2026, 12, 25, 18, 59, 59), CalendarDate(2026, 12, 25)),
    (DateTime.utc(2026, 12, 25, 19), CalendarDate(2026, 12, 26)),
    (DateTime.utc(2026, 12, 31, 19), CalendarDate(2027, 1, 1)),
  ]) {
    testWidgets('at $time it is $day at the farm', (tester) async {
      expect(containerAt(time).read(todayProvider), day);
    });
  }

  testWidgets('a new day comes after a night with the phone asleep', (
    tester,
  ) async {
    final container = containerAt(DateTime.utc(2026, 12, 25, 12));
    final days = <CalendarDate>[];
    container.listen(
      todayProvider,
      (_, day) => days.add(day),
      fireImmediately: true,
    );

    Future<void> phoneSays(AppLifecycleState state) =>
        tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          SystemChannels.lifecycle.name,
          SystemChannels.lifecycle.codec.encodeMessage('$state'),
          (_) {},
        );
    await phoneSays(AppLifecycleState.paused);
    // Timers stand still in a sleeping phone, so no time is pumped here.
    now = DateTime.utc(2026, 12, 26, 3);
    await phoneSays(AppLifecycleState.resumed);
    await tester.pump(Duration.zero);

    expect(days, [CalendarDate(2026, 12, 25), CalendarDate(2026, 12, 26)]);
  });
}
