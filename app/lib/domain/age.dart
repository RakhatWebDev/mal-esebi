import 'models/models.dart';

/// Full months from [birth] to [today], never less than 0.
int ageMonths(CalendarDate birth, CalendarDate today) {
  final months = _monthIndex(today) - _monthIndex(birth);
  final full = today.day < birth.day ? months - 1 : months;
  return full < 0 ? 0 : full;
}

/// No cow or sheep lives longer. A larger number is a typing mistake, for
/// example the year of birth in the field for years.
const maxAgeYears = 50;

/// The date of birth of an animal whose age was entered by hand.
///
/// Null when nothing was entered: such an age is unknown, not zero.
/// Throws [RangeError] when [years] or [months] is negative or the age is over
/// [maxAgeYears].
CalendarDate? birthFromApproxAge({
  num years = 0,
  num months = 0,
  required CalendarDate today,
}) {
  final age = years * 12 + months;
  if (years < 0 || months < 0 || age > maxAgeYears * 12) {
    throw RangeError('Not a possible age: $years years $months months');
  }
  if (age == 0) return null;

  final index = _monthIndex(today) - age.round();
  final year = index ~/ 12;
  final month = index % 12 + 1;
  final lastDay = DateTime.utc(year, month + 1, 0).day;
  return CalendarDate(year, month, today.day < lastDay ? today.day : lastDay);
}

/// Words for [ageText] in the language of the screen.
///
/// The domain has no texts of its own, so screens pass the ARB ones:
///
/// ```dart
/// AgeWords(
///   years: l10n.ageYears,
///   months: l10n.ageMonths,
///   lessThanMonth: l10n.ageLessThanMonth,
///   approx: l10n.ageApprox,
///   unknown: l10n.ageUnknown,
/// )
/// ```
class AgeWords {
  const AgeWords({
    required this.years,
    required this.months,
    required this.lessThanMonth,
    required this.approx,
    required this.unknown,
  });

  final String Function(int count) years;
  final String Function(int count) months;
  final String lessThanMonth;
  final String Function(String age) approx;
  final String unknown;
}

/// The age as screens show it, e.g. «примерно 2 года 6 мес».
String ageText(
  CalendarDate? birth, {
  required bool approx,
  required CalendarDate today,
  required AgeWords words,
}) {
  if (birth == null) return words.unknown;
  final total = ageMonths(birth, today);
  if (total == 0) return words.lessThanMonth;
  final years = total ~/ 12;
  final months = total % 12;
  final age = [
    if (years > 0) words.years(years),
    if (months > 0) words.months(months),
  ].join(' ');
  return approx ? words.approx(age) : age;
}

int _monthIndex(CalendarDate date) => date.year * 12 + date.month - 1;
