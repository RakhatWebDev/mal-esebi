import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/hay.dart';
import '../../domain/models/models.dart';
import '../../l10n/app_localizations.dart';
import '../common/clock.dart';
import '../common/farm_data.dart';
import '../shell/app_page.dart';
import 'hay_data.dart';
import 'hay_form.dart';
import 'hay_frost.dart';
import 'hay_groups.dart';
import 'hay_result.dart';

class HayScreen extends ConsumerWidget {
  const HayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final heads = ref.watch(herdCountsProvider)?.byGroup;
    final config = ref.watch(hayConfigProvider).value;
    final plan = ref.watch(hayPlanProvider);
    return AppPage(
      title: AppLocalizations.of(context).hayTitle,
      slivers: [
        if (heads != null && config != null && plan != null)
          // Not a lazy list: a field that scrolls away keeps its text.
          SliverToBoxAdapter(
            child: _content(context, ref, heads, config, plan),
          ),
      ],
    );
  }

  Widget _content(
    BuildContext context,
    WidgetRef ref,
    Map<AnimalGroup, int> heads,
    HayConfig config,
    HayPlan plan,
  ) {
    final today = ref.watch(todayProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        // The screen is opened for this answer.
        HayResult(plan: plan, stockDate: config.stockDate, today: today),
        // A stock that was typed yesterday and not saved is not today's.
        HayForm(key: ValueKey(today), plan: plan, baleKg: config.baleKg),
        HayFrost(percent: plan.frostPercent),
        HayGroups(
          heads: heads,
          plan: plan,
          onNorm: ref.watch(hayRepositoryProvider).setNorm,
        ),
        Text(
          AppLocalizations.of(context).hayNormsHint,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}
