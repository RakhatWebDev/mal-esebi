import '../data/repositories/animal_repository.dart';
import 'age.dart';
import 'find.dart';
import 'models/models.dart';
import 'tags.dart';

/// The animals that are expected to give birth, by the first day of the month.
/// The earliest month goes first, so past ones are at the top.
Map<CalendarDate, List<HerdEntry>> dueByMonth(Iterable<HerdEntry> herd) {
  final byMonth = <CalendarDate, List<HerdEntry>>{};
  for (final animal in herd) {
    if (animal.dueDate?.firstOfMonth case final month?) {
      byMonth.putIfAbsent(month, () => []).add(animal);
    }
  }
  return {
    for (final month in byMonth.keys.toList()..sort())
      month: sortedByTag(byMonth[month]!, (animal) => animal.tag),
  };
}

/// Ids of the mothers whose expected calving was the birth of one of the
/// [calves], so nobody is expected from them any more.
///
/// When it is not certain, the mother is left as she is: it is easy to clear a
/// month that is not needed, but one that was cleared by mistake is lost.
Set<String> mothersThatCalved(
  Iterable<Animal> calves, {
  required Iterable<HerdEntry> herd,
  required Iterable<HerdEntry> left,
}) {
  final mothers = Parents(Sex.female, herd: herd, left: left);
  return {
    for (final calf in calves)
      // The tag of a mother on another farm says nothing about this herd, and an
      // approximate date nothing about which pregnancy it was.
      if (!calf.isExample && calf.purchaseDate == null && !calf.birthApprox)
        if ((calf.motherTag, calf.birthDate) case (final tag?, final birth?))
          ?mothers
              .find(tag)
              .where((mother) => _wasExpected(birth, mother))
              .singleOrNull
              ?.id,
  };
}

/// Whether the calf born on [birth] is the one that [mother] is expected to
/// have. An older one was born before this pregnancy began.
bool _wasExpected(CalendarDate birth, HerdEntry mother) {
  final due = mother.dueDate;
  return due != null && ageMonths(birth, due) < _pregnancyMonths(mother);
}

int _pregnancyMonths(HerdEntry mother) => switch (mother.species) {
  Species.cattle => 9,
  Species.sheep => 5,
};
