import 'hay.dart';
import 'herd.dart';
import 'models/models.dart';

/// A card on the «Сегодня» screen.
sealed class TodayTask {
  const TodayTask();
}

/// The herd still has example animals.
class ExamplesTask extends TodayTask {
  const ExamplesTask(this.count);
  final int count;
}

/// Two animals have the same tag.
class TagConflictTask extends TodayTask {
  const TagConflictTask(this.tag);
  final String tag;
}

/// Animals that need an official tag now.
class TagsTask extends TodayTask {
  const TagsTask(this.count, {this.late = 0, this.deadline});
  final int count;

  /// How many of them should have got it already.
  final int late;

  /// The nearest last day of the others. Null when no date of birth is known.
  final CalendarDate? deadline;
}

/// Animals that are expected to give birth this month.
class CalvingTask extends TodayTask {
  const CalvingTask(this.count, {required this.expecting});
  final int count;

  /// In any month.
  final int expecting;
}

/// Animals that were not weighed for a long time or ever.
class WeighTask extends TodayTask {
  const WeighTask(this.count);
  final int count;
}

/// Always there, also when the hay is enough.
class HayTask extends TodayTask {
  const HayTask(this.plan);
  final HayPlan plan;
}

/// Animals whose age was entered by hand.
class ApproxAgeTask extends TodayTask {
  const ApproxAgeTask(this.count);
  final int count;
}

/// Changes that wait for the network.
class PendingTask extends TodayTask {
  const PendingTask(this.count);
  final int count;
}

/// Tasks in the order in which the screen shows them.
///
/// Empty when there are no animals: the screen invites to add the first one.
/// [pending] comes from the sync status, everything else from the herd.
/// Without a [hayPlan] the hay that was already eaten is not known.
List<TodayTask> todayTasks(
  HerdCounts herd,
  HayConfig hay, {
  int pending = 0,
  HayPlan? hayPlan,
}) => [
  if (herd.total > 0) ...[
    if (herd.examples > 0) ExamplesTask(herd.examples),
    for (final tag in herd.conflictingTags) TagConflictTask(tag),
    if (herd.tagsDue > 0)
      TagsTask(
        herd.tagsDue,
        late: herd.tagsLate,
        deadline: herd.nextTagDeadline,
      ),
    if (herd.expectingThisMonth > 0)
      CalvingTask(herd.expectingThisMonth, expecting: herd.expecting),
    if (herd.needsWeighing > 0) WeighTask(herd.needsWeighing),
    HayTask(hayPlan ?? hayCalc(herd.byGroup, hay)),
    if (herd.approxAge > 0) ApproxAgeTask(herd.approxAge),
    if (pending > 0) PendingTask(pending),
  ],
];
