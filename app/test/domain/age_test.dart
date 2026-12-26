import 'package:app/domain/age.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  test('years and months entered by hand are added up', () {
    expect(
      birthFromApproxAge(years: 5, months: 5, today: today),
      day('2021-07-25'),
    );
    expect(birthFromApproxAge(years: 1.5, today: today), day('2025-06-25'));
  });

  test('an empty age is an unknown date of birth', () {
    expect(birthFromApproxAge(today: today), isNull);
  });

  test('a negative age is refused', () {
    expect(() => birthFromApproxAge(years: -1, today: today), throwsRangeError);
    expect(
      () => birthFromApproxAge(months: -1, today: today),
      throwsRangeError,
    );
  });

  test('an age no animal reaches is refused', () {
    expect(birthFromApproxAge(years: 50, today: today), day('1976-12-25'));
    expect(
      () => birthFromApproxAge(years: 50, months: 1, today: today),
      throwsRangeError,
    );
    // The year of birth typed into the field for years.
    expect(
      () => birthFromApproxAge(years: 2021, today: today),
      throwsRangeError,
    );
  });

  test('an age entered by hand reads the same on any day of the month', () {
    for (var i = 0; i < 366; i++) {
      final now = day('2024-01-01').addDays(i);
      for (final months in [1, 11, 12, 24, 30, 61]) {
        final birth = birthFromApproxAge(months: months, today: now)!;
        expect(ageMonths(birth, now), months, reason: '$now');
      }
    }
  });

  test('years take the plural form of the language', () {
    String years(int n) => ageText(
      birthFromApproxAge(years: n, today: today),
      approx: false,
      today: today,
      words: ru,
    );
    expect([1, 2, 5, 11, 21].map(years), [
      '1 год',
      '2 года',
      '5 лет',
      '11 лет',
      '21 год',
    ]);
  });

  test('the day of an age is the first one on which it has that age', () {
    for (final birth in [
      '2024-01-31',
      '2024-02-29',
      '2025-08-30',
      '2026-01-01',
    ]) {
      for (var months = 1; months <= 40; months++) {
        final reached = dayOfAge(day(birth), months);
        expect(ageMonths(day(birth), reached), months, reason: birth);
        expect(
          ageMonths(day(birth), reached.addDays(-1)),
          months - 1,
          reason: birth,
        );
      }
    }
  });
}
