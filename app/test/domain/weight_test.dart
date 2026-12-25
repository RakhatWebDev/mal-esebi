import 'package:app/domain/weight.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  test('the last weight is the latest by date, not by entry', () {
    final late = weighing('2026-12-20', 410);
    final early = weighing('2026-11-20', 390, enteredAt: 5);
    expect(lastWeight([early, late]), late);
    expect(lastWeight([late, early]), late);
  });

  test('on the same day the one entered later wins', () {
    final first = weighing('2026-12-20', 410, enteredAt: 1);
    final second = weighing('2026-12-20', 412, enteredAt: 2);
    expect(lastWeight([first, second]), second);
    expect(lastWeight([second, first]), second);
  });

  test('deleted weighings do not count', () {
    final kept = weighing('2026-11-20', 390);
    final deleted = weighing('2026-12-20', 41, deleted: true);
    expect(lastWeight([kept, deleted]), kept);
    expect(gain([kept, deleted]), isNull);
    expect(lastWeight([deleted]), isNull);
  });

  test('gain is between the two last weighings', () {
    expect(
      gain([
        weighing('2026-10-01', 300),
        weighing('2026-12-20', 412.5),
        weighing('2026-11-20', 390),
      ]),
      (kg: 22.5, days: 30, kgPerDay: 0.8),
    );
  });

  test('gain is negative when the animal got lighter', () {
    expect(
      gain([weighing('2026-12-10', 400.3), weighing('2026-12-20', 390.2)]),
      (kg: -10.1, days: 10, kgPerDay: -1),
    );
  });

  test('no gain from one weighing or from two on the same day', () {
    expect(gain([]), isNull);
    expect(gain([weighing('2026-12-20', 400)]), isNull);
    expect(
      gain([
        weighing('2026-12-20', 400),
        weighing('2026-12-20', 402, enteredAt: 1),
      ]),
      isNull,
    );
  });
}
