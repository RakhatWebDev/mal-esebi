import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/repositories/animal_repository.dart';
import '../../domain/models/models.dart';
import '../../l10n/app_localizations.dart';
import '../animal/dates.dart';
import '../common/app_card.dart';
import '../common/clock.dart';
import '../common/farm_data.dart';
import '../common/theme.dart';
import '../shell/app_page.dart';
import '../shell/router.dart';
import 'calving_plan.dart';
import 'share_report.dart';

/// «График отёла»: how many animals are expected to give birth in each month.
/// Farms give it to the vet, who tags the young by it.
class CalvingScreen extends ConsumerWidget {
  const CalvingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final herd = ref.watch(herdProvider).value;
    final plans = calvingPlans(herd ?? const []);
    return AppPage(
      title: l10n.duePlan,
      backLabel: l10n.animalBackToHerd,
      slivers: [
        if (herd != null)
          CardList(
            children: [
              Text(
                plans.isEmpty ? l10n.duePlanEmpty : l10n.duePlanHint,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              for (final plan in plans)
                _Plan(plan, key: ValueKey(plan.species)),
              OutlinedButton(
                onPressed: () => context.go(Routes.markDue),
                child: Text(l10n.markMany, textAlign: TextAlign.center),
              ),
              if (plans.isNotEmpty)
                ShareReport(
                  title: l10n.duePlan,
                  text: () => calvingText(l10n, plans),
                  table: () => calvingTable(l10n, plans),
                  fileName: 'mal-esebi-calving-${ref.read(todayProvider)}',
                ),
            ],
          ),
      ],
    );
  }
}

class _Plan extends StatelessWidget {
  const _Plan(this.plan, {super.key});

  final CalvingPlan plan;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
            child: MergeSemantics(
              child: Row(
                spacing: 12,
                children: [
                  Expanded(
                    child: Text(
                      speciesTitle(l10n, plan.species),
                      style: text.titleLarge,
                    ),
                  ),
                  Text(l10n.valueHeads(headsIn(plan)), style: text.titleMedium),
                ],
              ),
            ),
          ),
          for (final MapEntry(key: month, value: animals)
              in plan.months.entries)
            _Month(month, animals, key: ValueKey(month)),
        ],
      ),
    );
  }
}

/// The number of heads in one month. Opens into the list of their numbers.
class _Month extends ConsumerWidget {
  const _Month(this.month, this.animals, {super.key});

  final CalendarDate month;
  final List<HerdEntry> animals;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final isPast = month < ref.watch(todayProvider).firstOfMonth;
    return ExpansionTile(
      tilePadding: const EdgeInsets.symmetric(horizontal: 14),
      childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
      expandedAlignment: AlignmentDirectional.centerStart,
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      shape: const Border(),
      title: Row(
        spacing: 12,
        children: [
          Expanded(
            child: Text(
              formatMonth(month, l10n.localeName),
              style: text.labelLarge,
            ),
          ),
          Text(l10n.valueHeads(animals.length), style: text.labelLarge),
        ],
      ),
      subtitle: isPast
          ? Text(
              l10n.duePast,
              style: text.bodyMedium!.copyWith(color: AppColors.warn),
            )
          : null,
      children: [
        for (final animal in animals) Text(animalNumbers(l10n, animal)),
      ],
    );
  }
}
