import '../data/repositories/animal_repository.dart';
import 'groups.dart';
import 'inzh.dart';
import 'models/models.dart';
import 'tagging.dart';
import 'tags.dart';
import 'weight.dart';

/// Filters of the herd list in the order in which the screen shows them.
enum HerdFilter {
  all(null),
  cow(AnimalGroup.cow),
  bull(AnimalGroup.bull),
  heifer(AnimalGroup.heifer),
  steer(AnimalGroup.steer),
  calf(AnimalGroup.calf),
  sheep(AnimalGroup.sheep),
  needsWeighing(null),
  approxAge(null),

  /// The number is temporary.
  noTag(null),

  /// A month of the expected calving is marked.
  due(null),

  /// Not in the herd any more.
  left(null);

  const HerdFilter(this.group);

  factory HerdFilter.ofGroup(AnimalGroup group) =>
      values.firstWhere((filter) => filter.group == group);

  /// Null when the filter is not about a group.
  final AnimalGroup? group;
}

/// Animals that pass [filter] and have [query] in the tag or in an old tag,
/// sorted by tag. A number of the state register is found by its beginning or
/// its last digits, at least four characters.
///
/// Those without a tag go from the oldest, whose tag is needed first, and those
/// that are expected to give birth go by month. [HerdFilter.left] is about
/// [left] instead of the [herd] and keeps their order.
List<HerdEntry> filterHerd(
  Iterable<HerdEntry> herd, {
  Iterable<HerdEntry> left = const [],
  required CalendarDate today,
  required FarmSettings settings,
  HerdFilter filter = HerdFilter.all,
  String query = '',
}) {
  final text = query.trim().toLowerCase();
  bool passes(HerdEntry entry) => switch (filter) {
    HerdFilter.all || HerdFilter.left => true,
    HerdFilter.needsWeighing => needsWeighing(entry.lastWeighing, today),
    HerdFilter.approxAge => entry.birthApprox,
    HerdFilter.noTag => entry.tagTemp,
    HerdFilter.due => entry.dueDate != null,
    _ => groupOf(entry, today, settings) == filter.group,
  };
  bool has(String number) => number.toLowerCase().contains(text);
  // On one farm these numbers begin alike, so a few digits from the middle
  // would find the whole herd.
  final number = withoutSpaces(text);
  bool isInzh(String inzh) =>
      number.length >= 4 && (inzh.startsWith(number) || inzh.endsWith(number));
  bool matches(HerdEntry entry) =>
      has(entry.tag) ||
      entry.oldTags.any(has) ||
      isInzh((entry.inzh ?? '').toLowerCase());
  final entries = (filter == HerdFilter.left ? left : herd).where(
    (entry) => matches(entry) && passes(entry),
  );
  if (filter == HerdFilter.left) return entries.toList();
  final found = sortedByTag(entries, (entry) => entry.tag);
  return switch (filter) {
    HerdFilter.noTag => _earliestFirst(found, (entry) => entry.birthDate),
    HerdFilter.due => _earliestFirst(found, (entry) => entry.dueDate),
    _ => found,
  };
}

/// [animals] by [dayOf], those without a day at the top. Animals of one day
/// stay in the order in which they were.
List<HerdEntry> _earliestFirst(
  List<HerdEntry> animals,
  CalendarDate? Function(HerdEntry animal) dayOf,
) {
  final byDay = <CalendarDate?, List<HerdEntry>>{};
  for (final animal in animals) {
    byDay.putIfAbsent(dayOf(animal), () => []).add(animal);
  }
  return [
    ...?byDay[null],
    for (final day in byDay.keys.nonNulls.toList()..sort()) ...byDay[day]!,
  ];
}

/// Numbers for the filters, the «Сегодня» screen and the hay calculation.
class HerdCounts {
  const HerdCounts({
    required this.total,
    required this.byGroup,
    required this.needsWeighing,
    required this.approxAge,
    required this.examples,
    required this.conflictingTags,
    required this.withoutTag,
    required this.tagsDue,
    required this.tagsLate,
    required this.nextTagDeadline,
    required this.expecting,
    required this.expectingThisMonth,
    required this.left,
    required this.leftExamples,
  });

  final int total;

  /// Has every group, also those without animals.
  final Map<AnimalGroup, int> byGroup;
  final int needsWeighing;
  final int approxAge;
  final int examples;

  /// Tags that the server found on more than one animal, each one once.
  final List<String> conflictingTags;

  /// Animals with a temporary number.
  final int withoutTag;

  /// Those of them that need a tag now, see [tagDue].
  final int tagsDue;

  /// Those of them whose last day has passed.
  final int tagsLate;

  /// The nearest last day that has not passed yet. Null when there is none.
  final CalendarDate? nextTagDeadline;

  /// Animals with a month of the expected calving, also a past one.
  final int expecting;
  final int expectingThisMonth;

  /// Animals that are not in the herd any more. The numbers above do not have
  /// them.
  final int left;

  /// Examples among [left].
  final int leftExamples;

  int of(HerdFilter filter) => switch (filter) {
    HerdFilter.all => total,
    HerdFilter.needsWeighing => needsWeighing,
    HerdFilter.approxAge => approxAge,
    HerdFilter.noTag => withoutTag,
    HerdFilter.due => expecting,
    HerdFilter.left => left,
    _ => byGroup[filter.group]!,
  };
}

HerdCounts countHerd(
  Iterable<HerdEntry> herd, {
  Iterable<HerdEntry> left = const [],
  required CalendarDate today,
  required FarmSettings settings,
}) {
  final byGroup = {for (final group in AnimalGroup.values) group: 0};
  final conflicts = <String>{};
  var total = 0, unweighed = 0, approx = 0, examples = 0;
  var withoutTag = 0, tagsDue = 0, tagsLate = 0;
  var expecting = 0, expectingThisMonth = 0;
  CalendarDate? nextDeadline;
  for (final entry in herd) {
    total++;
    byGroup.update(groupOf(entry, today, settings), (count) => count + 1);
    if (needsWeighing(entry.lastWeighing, today)) unweighed++;
    if (entry.birthApprox) approx++;
    if (entry.isExample) examples++;
    if (entry.tagConflict) conflicts.add(entry.tag);
    if (entry.tagTemp) withoutTag++;
    if (tagDue(entry, today)) {
      tagsDue++;
      if (entry.birthDate case final birth?) {
        final deadline = tagDeadline(birth);
        if (deadline < today) {
          tagsLate++;
        } else if (nextDeadline == null || deadline < nextDeadline) {
          nextDeadline = deadline;
        }
      }
    }
    if (entry.dueDate case final due?) {
      expecting++;
      if (due.firstOfMonth == today.firstOfMonth) expectingThisMonth++;
    }
  }
  return HerdCounts(
    total: total,
    byGroup: byGroup,
    needsWeighing: unweighed,
    approxAge: approx,
    examples: examples,
    conflictingTags: conflicts.toList()..sort(compareTags),
    withoutTag: withoutTag,
    tagsDue: tagsDue,
    tagsLate: tagsLate,
    nextTagDeadline: nextDeadline,
    expecting: expecting,
    expectingThisMonth: expectingThisMonth,
    left: left.length,
    leftExamples: left.where((entry) => entry.isExample).length,
  );
}
