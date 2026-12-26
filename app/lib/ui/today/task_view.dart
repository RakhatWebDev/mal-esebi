import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/hay.dart';
import '../../domain/herd.dart';
import '../../domain/models/models.dart';
import '../../domain/today.dart';
import '../../l10n/app_localizations.dart';
import '../animal/dates.dart';
import '../common/clock.dart';
import '../common/numbers.dart';
import '../common/task_card.dart';
import '../hay/hay_texts.dart';
import '../herd/herd_view.dart';
import '../shell/router.dart';
import 'examples_banner.dart';

/// The card of one [TodayTask].
class TaskView extends ConsumerWidget {
  const TaskView(this.task, {super.key});

  final TodayTask task;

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
      HayTask(:final plan) => _hay(context, plan, ref.watch(todayProvider)),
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

  Widget _hay(BuildContext context, HayPlan plan, CalendarDate today) {
    final l10n = AppLocalizations.of(context);
    void openHay() => context.go(Routes.hay);
    if (plan.season == HaySeason.over) {
      return TaskCard(
        title: l10n.tabHay,
        hint: plan.overText(l10n),
        action: l10n.todayOpenHay,
        tone: TaskTone.quiet,
        onTap: openHay,
      );
    }
    final daily = l10n.todayHayDaily(formatHay(plan.dailyT));
    final days = formatNumber(plan.daysLeft);
    return TaskCard(
      title: plan.lastsText(l10n, today: today) ?? daily,
      hint: [
        ?switch (plan) {
          // There is nothing to say about the stock.
          HayPlan(hasStock: false) || HayPlan(stockT: 0, shortT: 0) =>
            plan.season == HaySeason.ahead ? null : daily,
          HayPlan(season: HaySeason.now || HaySeason.ahead) => plan.seasonText(
            l10n,
          ),
          HayPlan(:final shortT) when shortT > 0 => l10n.todayHayShort(
            days,
            formatHay(shortT),
          ),
          _ => l10n.todayHayEnough(days),
        },
        ?plan.startsText(l10n, today: today),
        ?plan.frostText(l10n),
      ].join('\n'),
      action: l10n.todayOpenHay,
      tone: !plan.hasStock || plan.shortT > 0
          ? TaskTone.warning
          : TaskTone.normal,
      onTap: openHay,
    );
  }
}
