import 'models/models.dart';

/// An animal is weighed again when more than this many days have passed.
const weighingIntervalDays = 30;

/// The change of weight between two weighings.
///
/// `kg` and `kgPerDay` are rounded to one decimal and are negative when the
/// animal got lighter.
typedef Gain = ({double kg, int days, double kgPerDay});

/// The latest weighing by date, then by the time it was entered.
Weighing? lastWeight(Iterable<Weighing> history) =>
    _newestFirst(history).firstOrNull;

/// The gain between the two last weighings.
///
/// Null when there are fewer than two or both were made on the same day.
Gain? gain(Iterable<Weighing> history) {
  final newest = _newestFirst(history);
  if (newest.length < 2) return null;
  final days = newest[0].date.daysSince(newest[1].date);
  if (days == 0) return null;
  final kg = _oneDecimal(newest[0].kg - newest[1].kg);
  return (kg: kg, days: days, kgPerDay: _oneDecimal(kg / days));
}

/// Whether an animal last weighed at [last] should be weighed again.
bool needsWeighing(Weighing? last, CalendarDate today) =>
    last == null || today.daysSince(last.date) > weighingIntervalDays;

List<Weighing> _newestFirst(Iterable<Weighing> history) =>
    history.where((w) => w.deletedAt == null).toList()..sort((a, b) {
      final byDate = b.date.compareTo(a.date);
      return byDate != 0 ? byDate : b.createdAt.compareTo(a.createdAt);
    });

double _oneDecimal(double value) => (value * 10).round() / 10;
