/// A day on the calendar without time or time zone, e.g. a date of birth.
///
/// `DateTime` is not used for such values: midnight moves to another day when
/// it is converted between UTC and local time.
final class CalendarDate implements Comparable<CalendarDate> {
  /// Throws [ArgumentError] when there is no such day, e.g. 30 February.
  factory CalendarDate(int year, int month, int day) {
    final utc = DateTime.utc(year, month, day);
    if (utc.year != year || utc.month != month || utc.day != day) {
      throw ArgumentError('No such day: $year-$month-$day');
    }
    return CalendarDate._(utc);
  }

  const CalendarDate._(this._utc);

  /// The day at the farm at [instant].
  factory CalendarDate.onFarm(DateTime instant) {
    final farm = instant.toUtc().add(farmUtcOffset);
    return CalendarDate._(DateTime.utc(farm.year, farm.month, farm.day));
  }

  /// Parses `YYYY-MM-DD`. Throws [FormatException] for anything else.
  factory CalendarDate.fromJson(String json) {
    final match = _iso.firstMatch(json);
    if (match == null) throw FormatException('Not a YYYY-MM-DD date', json);
    try {
      return CalendarDate(
        int.parse(match[1]!),
        int.parse(match[2]!),
        int.parse(match[3]!),
      );
    } on ArgumentError {
      throw FormatException('No such day', json);
    }
  }

  /// Asia/Oral. Kazakhstan has a single time zone without summer time.
  static const farmUtcOffset = Duration(hours: 5);

  static final _iso = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

  final DateTime _utc;

  int get year => _utc.year;
  int get month => _utc.month;
  int get day => _utc.day;

  CalendarDate get firstOfMonth => CalendarDate(year, month, 1);

  CalendarDate addDays(int days) =>
      CalendarDate._(DateTime.utc(year, month, day + days));

  /// Whole days from [other] to this day; negative when [other] is later.
  int daysSince(CalendarDate other) => _utc.difference(other._utc).inDays;

  bool operator <(CalendarDate other) => compareTo(other) < 0;
  bool operator <=(CalendarDate other) => compareTo(other) <= 0;
  bool operator >(CalendarDate other) => compareTo(other) > 0;
  bool operator >=(CalendarDate other) => compareTo(other) >= 0;

  String toJson() =>
      '${'$year'.padLeft(4, '0')}-'
      '${'$month'.padLeft(2, '0')}-'
      '${'$day'.padLeft(2, '0')}';

  @override
  int compareTo(CalendarDate other) => _utc.compareTo(other._utc);

  @override
  bool operator ==(Object other) => other is CalendarDate && other._utc == _utc;

  @override
  int get hashCode => _utc.hashCode;

  @override
  String toString() => toJson();
}
