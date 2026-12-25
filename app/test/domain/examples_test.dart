import 'package:app/domain/examples.dart';
import 'package:app/domain/models/models.dart';
import 'package:app/domain/weight.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final today = CalendarDate(2026, 12, 25);
  final herd = exampleHerd(today);

  test('every example is marked and has its own tag', () {
    expect(herd.every((e) => e.animal.isExample), isTrue);
    expect(herd.map((e) => e.animal.tag).toSet(), hasLength(herd.length));
  });

  test('nothing is in the future, also on the last day of February', () {
    for (final today in [today, CalendarDate(2028, 2, 29)]) {
      for (final (:animal, :weighings) in exampleHerd(today)) {
        final birth = animal.birthDate!;
        expect(birth <= today, isTrue, reason: animal.tag);
        for (final weighing in weighings) {
          expect(weighing.date >= birth, isTrue, reason: animal.tag);
          expect(weighing.date <= today, isTrue, reason: animal.tag);
        }
      }
    }
  });

  test('weighings go from the oldest to the newest', () {
    for (final (:animal, :weighings) in herd) {
      final dates = [for (final w in weighings) w.date];
      expect(dates, [...dates]..sort(), reason: animal.tag);
    }
  });

  test('there is something to see in every filter', () {
    expect(herd.any((e) => e.animal.birthApprox), isTrue);
    expect(herd.any((e) => e.weighings.isEmpty), isTrue);
    expect(herd.any((e) => e.weighings.length > 1), isTrue);
    expect(
      herd.any(
        (e) =>
            e.weighings.isNotEmpty &&
            today.daysSince(e.weighings.last.date) > weighingIntervalDays,
      ),
      isTrue,
    );
  });
}
