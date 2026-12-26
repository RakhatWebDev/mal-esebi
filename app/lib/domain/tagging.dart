import '../data/repositories/animal_repository.dart';
import 'models/models.dart';

/// A calf or a lamb gets its tag after this many days.
const untaggedDays = 7;

/// Working days to put the tag on after that.
const taggingWorkingDays = 14;

/// Whether it is time to put an official tag on [animal]. One whose date of
/// birth is unknown is taken for old enough.
bool tagDue(HerdEntry animal, CalendarDate today) {
  final birth = animal.birthDate;
  return animal.tagTemp &&
      (birth == null || today.daysSince(birth) >= untaggedDays);
}

/// The last day to put a tag on an animal born on [birth].
///
/// Public holidays are taken for working days, so this day can come earlier
/// than by law, but not later.
CalendarDate tagDeadline(CalendarDate birth) {
  var day = birth.addDays(untaggedDays);
  for (var left = taggingWorkingDays; left > 0;) {
    day = day.addDays(1);
    if (!_isWeekend(day)) left--;
  }
  return day;
}

bool _isWeekend(CalendarDate date) =>
    DateTime.utc(date.year, date.month, date.day).weekday >= DateTime.saturday;

/// A number for a calf that has no tag yet: the number of its mother and the
/// first one after `/` that is free in the [herd], e.g. `0412/1`.
///
/// Null without a mother: then a person makes the number up.
String? temporaryTag(String motherTag, Iterable<HerdEntry> herd) {
  final mother = motherTag.trim();
  if (mother.isEmpty) return null;
  final taken = {for (final animal in herd) animal.tag};
  var number = 1;
  while (taken.contains('$mother/$number')) {
    number++;
  }
  return '$mother/$number';
}
