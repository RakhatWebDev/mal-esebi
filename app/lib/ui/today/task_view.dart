import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/hay.dart';
import '../../domain/herd.dart';
import '../../domain/today.dart';
import '../../l10n/app_localizations.dart';
import '../animal/dates.dart';
import '../common/numbers.dart';
import '../common/task_card.dart';
import '../herd/herd_view.dart';
import '../shell/router.dart';
import 'examples_banner.dart';

/// The card of one [TodayTask].
class TaskView extends ConsumerWidget {
  const TaskView(this.task, {super.key, required this.daysOnHay});

  final TodayTask task;
  final int daysOnHay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    void openHerd({HerdFilter filter = HerdFilter.all, String query = ''}) {
      ref.read(herdViewProvider.notifier).show(filter: filter, query: query);
      context.go(Routes.herd);
    }

    return switch (task) {
      ExamplesTask(:final count) => ExamplesBanner(count),
      TagConflictTask(:final tag) => TaskCard(
        title: l10n.todayTagConflict(tag),
        hint: l10n.todayTagConflictHint,
        action: l10n.todayOpenList,
        tone: TaskTone.warning,
        onTap: () => openHerd(query: tag),
      ),
      TagsTask(:final count, :final late, :final deadline) => TaskCard(
        title: l10n.todayTags(count),
        hint: switch (deadline) {
          _ when late > 0 => l10n.todayTagsLate(late),
          final day? => l10n.todayTagsSoon(formatDate(day)),
          null => l10n.animalNoTag,
        },
        action: l10n.todayOpenList,
        tone: late > 0 ? TaskTone.warning : TaskTone.normal,
        onTap: () => openHerd(filter: HerdFilter.noTag),
      ),
      CalvingTask(:final count, :final expecting) => TaskCard(
        title: l10n.todayDue(count),
        hint: '${l10n.filterDue}: ${formatNumber(expecting)}',
        action: l10n.todayOpenList,
        onTap: () => openHerd(filter: HerdFilter.due),
      ),
      WeighTask(:final count) => TaskCard(
        title: l10n.todayWeigh(count),
        hint: l10n.todayWeighHint,
        action: l10n.todayOpenList,
        onTap: () => openHerd(filter: HerdFilter.needsWeighing),
      ),
      HayTask(:final plan) => _hay(context, plan),
      ApproxAgeTask(:final count) => TaskCard(
        title: l10n.todayApprox(count),
        hint: l10n.todayApproxHint,
        action: l10n.todayOpenList,
        tone: TaskTone.quiet,
        onTap: () => openHerd(filter: HerdFilter.approxAge),
      ),
      PendingTask(:final count) => TaskCard(
        title: l10n.todayPending(count),
        hint: l10n.todayPendingHint,
        tone: TaskTone.quiet,
      ),
    };
  }

  Widget _hay(BuildContext context, HayPlan plan) {
    final l10n = AppLocalizations.of(context);
    final days = formatNumber(daysOnHay);
    final daily = l10n.todayHayDaily(formatTonnes(plan.dailyT));
    final (title, hint, tone) = switch (plan) {
      HayPlan(hasStock: false) => (
        l10n.todayHayNoStock,
        daily,
        TaskTone.warning,
      ),
      HayPlan(:final shortT, :final lastsDays?) when shortT > 0 => (
        l10n.todayHayLasts(formatNumber(lastsDays)),
        l10n.todayHayShort(days, formatTonnes(shortT)),
        TaskTone.warning,
      ),
      HayPlan(:final lastsDays?) => (
        l10n.todayHayLasts(formatNumber(lastsDays)),
        l10n.todayHayEnough(days),
        TaskTone.normal,
      ),
      // Every norm is 0.
      _ => (daily, l10n.todayHayEnough(days), TaskTone.normal),
    };
    return TaskCard(
      title: title,
      hint: hint,
      action: l10n.todayOpenHay,
      tone: tone,
      onTap: () => context.go(Routes.hay),
    );
  }
}
