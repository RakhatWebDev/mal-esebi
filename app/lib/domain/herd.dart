import '../data/repositories/animal_repository.dart';
import 'groups.dart';
import 'models/models.dart';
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
  approxAge(null);

  const HerdFilter(this.group);

  factory HerdFilter.ofGroup(AnimalGroup group) =>
      values.firstWhere((filter) => filter.group == group);

  /// Null when the filter is not about a group.
  final AnimalGroup? group;
}

/// Animals that pass [filter] and have [query] in the tag, sorted by tag.
List<HerdEntry> filterHerd(
  Iterable<HerdEntry> herd, {
  required CalendarDate today,
  required FarmSettings settings,
  HerdFilter filter = HerdFilter.all,
  String query = '',
}) {
  final text = query.trim().toLowerCase();
  bool passes(HerdEntry entry) => switch (filter) {
    HerdFilter.all => true,
    HerdFilter.needsWeighing => needsWeighing(entry.lastWeighing, today),
    HerdFilter.approxAge => entry.birthApprox,
    _ => groupOf(entry, today, settings) == filter.group,
  };
  return [
    for (final entry in herd)
      if (entry.tag.toLowerCase().contains(text) && passes(entry)) entry,
  ]..sort((a, b) => compareTags(a.tag, b.tag));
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
  });

  final int total;

  /// Has every group, also those without animals.
  final Map<AnimalGroup, int> byGroup;
  final int needsWeighing;
  final int approxAge;
  final int examples;

  /// Tags that the server found on more than one animal, each one once.
  final List<String> conflictingTags;

  int of(HerdFilter filter) => switch (filter) {
    HerdFilter.all => total,
    HerdFilter.needsWeighing => needsWeighing,
    HerdFilter.approxAge => approxAge,
    _ => byGroup[filter.group]!,
  };
}

HerdCounts countHerd(
  Iterable<HerdEntry> herd, {
  required CalendarDate today,
  required FarmSettings settings,
}) {
  final byGroup = {for (final group in AnimalGroup.values) group: 0};
  final conflicts = <String>{};
  var total = 0, unweighed = 0, approx = 0, examples = 0;
  for (final entry in herd) {
    total++;
    byGroup.update(groupOf(entry, today, settings), (count) => count + 1);
    if (needsWeighing(entry.lastWeighing, today)) unweighed++;
    if (entry.birthApprox) approx++;
    if (entry.isExample) examples++;
    if (entry.tagConflict) conflicts.add(entry.tag);
  }
  return HerdCounts(
    total: total,
    byGroup: byGroup,
    needsWeighing: unweighed,
    approxAge: approx,
    examples: examples,
    conflictingTags: conflicts.toList()..sort(compareTags),
  );
}
