import 'package:app/domain/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reads and writes YYYY-MM-DD', () {
    expect(CalendarDate.fromJson('2024-02-29').toJson(), '2024-02-29');
    expect(CalendarDate(987, 6, 5).toJson(), '0987-06-05');
  });

  test('refuses days that do not exist and other formats', () {
    expect(() => CalendarDate(2026, 2, 29), throwsArgumentError);
    for (final bad in ['2026-02-29', '2026-13-01', '25.12.2026', '2026-1-5']) {
      expect(() => CalendarDate.fromJson(bad), throwsFormatException);
    }
  });

  test('the day at the farm changes at 19:00 UTC', () {
    expect(
      CalendarDate.onFarm(DateTime.utc(2026, 12, 25, 18, 59)),
      CalendarDate(2026, 12, 25),
    );
    expect(
      CalendarDate.onFarm(DateTime.utc(2026, 12, 25, 19)),
      CalendarDate(2026, 12, 26),
    );
  });

  test('counts days across months, years and clock changes', () {
    final day = CalendarDate(2024, 2, 28);
    expect(day.addDays(2), CalendarDate(2024, 3, 1));
    expect(CalendarDate(2025, 1, 1).daysSince(CalendarDate(2024, 1, 1)), 366);
    expect(day.daysSince(CalendarDate(2024, 3, 1)), -2);
  });

  test('compares by day', () {
    final a = CalendarDate(2026, 1, 9);
    final b = CalendarDate(2026, 1, 10);
    expect(a < b && b > a && a <= a && a >= a, isTrue);
    expect(a == CalendarDate.fromJson('2026-01-09'), isTrue);
    expect({a, CalendarDate(2026, 1, 9)}, hasLength(1));
  });
}
