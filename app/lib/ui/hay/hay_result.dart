import 'package:material_ui/material_ui.dart';

import '../../domain/hay.dart';
import '../../l10n/app_localizations.dart';
import '../common/app_card.dart';
import '../common/numbers.dart';
import '../common/theme.dart';
import 'hay_texts.dart';

/// How much hay is needed and how long the stock lasts.
class HayResult extends StatelessWidget {
  const HayResult({super.key, required this.plan, required this.daysOnHay});

  final HayPlan plan;
  final int daysOnHay;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lastsDays = plan.hasStock ? plan.lastsDays : null;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          _Line(l10n.hayDaily, l10n.valueTonnes(formatHay(plan.dailyT))),
          _Line(
            l10n.hayNeed(formatNumber(daysOnHay)),
            l10n.valueTonnes(formatHay(plan.needT)),
          ),
          _Line(
            l10n.hayLasts,
            lastsDays == null ? '—' : l10n.valueDays(formatNumber(lastsDays)),
          ),
          if (lastsDays != null)
            plan.shortT > 0
                ? _Verdict(
                    l10n.hayShort(formatHay(plan.shortT)),
                    color: AppColors.warn,
                    background: AppColors.warnSoft,
                  )
                : _Verdict(
                    l10n.hayEnough(formatHay(plan.leftT)),
                    color: AppColors.accent,
                    background: AppColors.accentSoft,
                  ),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return MergeSemantics(
      child: Row(
        spacing: 12,
        children: [
          Expanded(child: Text(label, style: text.bodySmall)),
          Text(value, style: text.titleMedium),
        ],
      ),
    );
  }
}

class _Verdict extends StatelessWidget {
  const _Verdict(this.text, {required this.color, required this.background});

  final String text;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelLarge!.copyWith(color: color),
      ),
    ),
  );
}
