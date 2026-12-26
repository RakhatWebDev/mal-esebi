import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/hay.dart';
import '../../domain/models/models.dart';
import '../../l10n/app_localizations.dart';
import '../common/farm_data.dart';
import '../shell/app_page.dart';
import 'hay_groups.dart';
import 'hay_result.dart';
import 'saved_number_field.dart';

class HayScreen extends ConsumerWidget {
  const HayScreen({super.key});

  /// More than any farm has, and still fits the column on the server.
  static const _maxStockT = 99999.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final heads = ref.watch(herdCountsProvider)?.byGroup;
    final config = ref.watch(hayConfigProvider).value;
    return AppPage(
      title: AppLocalizations.of(context).hayTitle,
      slivers: [
        if (heads != null && config != null)
          // Not a lazy list: a field that scrolls away keeps its text.
          SliverToBoxAdapter(child: _content(context, ref, heads, config)),
      ],
    );
  }

  Widget _content(
    BuildContext context,
    WidgetRef ref,
    Map<AnimalGroup, int> heads,
    HayConfig config,
  ) {
    final l10n = AppLocalizations.of(context);
    final hay = ref.watch(hayRepositoryProvider);
    final plan = hayCalc(heads, config);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: 12,
          children: [
            Expanded(
              child: SavedNumberField(
                label: l10n.fieldDaysOnHay,
                value: config.daysOnHay.toDouble(),
                max: 366,
                decimals: 0,
                onSave: (days) => hay.setDaysOnHay(days.round()),
              ),
            ),
            Expanded(
              child: SavedNumberField(
                label: l10n.fieldStock,
                value: plan.hasStock ? config.stockT : null,
                max: _maxStockT,
                hint: '0',
                onSave: hay.setStock,
              ),
            ),
          ],
        ),
        // Before the groups: the screen is opened for this answer, and after
        // six groups it would be under the bottom bar.
        HayResult(plan: plan, daysOnHay: config.daysOnHay),
        HayGroups(
          heads: heads,
          plan: plan,
          norms: config.norms,
          onNorm: hay.setNorm,
        ),
        Text(l10n.hayNormsHint, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
