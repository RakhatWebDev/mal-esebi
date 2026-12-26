import '../data/repositories/animal_repository.dart';
import 'models/models.dart';
import 'tags.dart';

/// The first day of an animal in the herd: the day it was bought or born. Null
/// when it is unknown: such an animal is taken for one that was always there.
CalendarDate? arrivalDate(HerdEntry animal) =>
    animal.purchaseDate ?? animal.birthDate;

/// How the herd changed in a month. The lists go by date.
///
/// `start` and those who came, without those who left, is always `end`.
class HerdMovement {
  const HerdMovement({
    required this.start,
    required this.born,
    required this.bought,
    required this.left,
    required this.end,
  });

  /// Heads at the beginning of the month.
  final int start;

  /// Has no bought animals, also when they were born in the same month.
  final List<HerdEntry> born;
  final List<HerdEntry> bought;

  /// Has every reason, also those without animals.
  final Map<LeftReason, List<HerdEntry>> left;

  /// Heads at the end of the month.
  final int end;
}

/// The movement in the month in which the day [month] is. [left] are all
/// animals that left the [herd] at any time.
HerdMovement movement(
  CalendarDate month, {
  required Iterable<HerdEntry> herd,
  required Iterable<HerdEntry> left,
}) {
  final first = month.firstOfMonth;
  final next = first.addDays(31).firstOfMonth;
  bool isInMonth(CalendarDate? day) =>
      day != null && day >= first && day < next;

  final born = <HerdEntry>[];
  final bought = <HerdEntry>[];
  final gone = {for (final reason in LeftReason.values) reason: <HerdEntry>[]};
  var start = 0;
  var end = 0;
  for (final animal in [...herd, ...left]) {
    final leftOn = animal.leftDate;
    var came = arrivalDate(animal);
    // One of the days is wrong, and it is not known which.
    if (came != null && leftOn != null && came > leftOn) came = null;

    bool isThereOn(CalendarDate day) =>
        (came == null || came < day) && (leftOn == null || leftOn >= day);
    if (isThereOn(first)) start++;
    if (isThereOn(next)) end++;
    if (isInMonth(came)) {
      (animal.purchaseDate == null ? born : bought).add(animal);
    }
    if (isInMonth(leftOn)) gone[animal.leftReason]!.add(animal);
  }
  return HerdMovement(
    start: start,
    born: _byDay(born, arrivalDate),
    bought: _byDay(bought, arrivalDate),
    left: gone.map(
      (reason, animals) =>
          MapEntry(reason, _byDay(animals, (animal) => animal.leftDate)),
    ),
    end: end,
  );
}

List<HerdEntry> _byDay(
  List<HerdEntry> animals,
  CalendarDate? Function(HerdEntry animal) dayOf,
) => animals
  ..sort((a, b) {
    final byDay = dayOf(a)!.compareTo(dayOf(b)!);
    return byDay != 0 ? byDay : compareTags(a.tag, b.tag);
  });
