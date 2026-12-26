import 'package:material_ui/material_ui.dart';

import '../../domain/hay.dart';
import '../../domain/models/models.dart';
import '../../l10n/app_localizations.dart';
import '../common/app_card.dart';
import '../common/numbers.dart';
import 'hay_texts.dart';
import 'saved_number_field.dart';

/// Heads, the norm and tonnes a day of every group.
class HayGroups extends StatelessWidget {
  const HayGroups({
    super.key,
    required this.heads,
    required this.plan,
    required this.norms,
    required this.onNorm,
  });

  final Map<AnimalGroup, int> heads;
  final HayPlan plan;
  final HayNorms norms;
  final Future<void> Function(AnimalGroup group, double kg) onNorm;

  static const _maxNormKg = 999.0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Text(_capitalized(l10n.hayNorm), style: text.titleMedium),
          for (final group in AnimalGroup.values)
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: 12,
              children: [
                Expanded(
                  child: SavedNumberField(
                    label: l10n.groupPlural(group.code),
                    value: norms.of(group),
                    max: _maxNormKg,
                    onSave: (kg) => onNorm(group, kg),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${l10n.hayHeads}: ${formatNumber(heads[group]!)}',
                        style: text.bodySmall,
                      ),
                      Text(
                        '${l10n.hayPerDay}: '
                        '${formatHay(plan.dailyByGroupT[group]!)}',
                      ),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

String _capitalized(String text) => text[0].toUpperCase() + text.substring(1);
