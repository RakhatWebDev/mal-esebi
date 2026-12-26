import 'package:material_ui/material_ui.dart';

import '../../domain/hay.dart';
import '../../domain/models/models.dart';
import '../../l10n/app_localizations.dart';
import '../common/app_card.dart';
import '../common/numbers.dart';
import '../common/theme.dart';
import 'hay_texts.dart';

/// How much hay there is, until when it lasts and how much is missing.
class HayResult extends StatelessWidget {
  const HayResult({
    super.key,
    required this.plan,
    required this.stockDate,
    required this.today,
  });

  final HayPlan plan;

  /// The day on which the stock was entered.
  final CalendarDate? stockDate;
  final CalendarDate today;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    if (plan.season == HaySeason.over) {
      return AppCard(child: Text(l10n.haySeasonOver(formatHay(plan.stockT))));
    }
    final lasts = plan.lastsText(l10n, today: today);
    final starts = plan.startsText(l10n, today: today);
    final frost = plan.frostText(l10n);
    final entered = plan.hasStock ? stockDate : null;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          if (lasts != null) Text(lasts, style: text.titleLarge),
          if (plan.stockT > 0) Text(plan.leftText(l10n)),
          if (starts != null) Text(starts),
          if (plan.hasStock && plan.lastsDays != null)
            _Verdict(_verdict(l10n), isShort: plan.shortT > 0),
          _Line(l10n.hayDaily, l10n.valueTonnes(formatHay(plan.dailyT))),
          _Line(
            l10n.hayNeed(formatNumber(plan.daysLeft)),
            l10n.valueTonnes(formatHay(plan.needT)),
          ),
          if (frost != null) Text(frost, style: text.labelLarge),
          if (entered != null)
            Text(
              l10n.hayStockOn(formatHayDay(entered, l10n, today: today)),
              style: text.bodySmall,
            ),
        ],
      ),
    );
  }

  String _verdict(AppLocalizations l10n) => switch (plan) {
    HayPlan(season: HaySeason.now || HaySeason.ahead) => plan.seasonText(l10n),
    HayPlan(:final shortT) when shortT > 0 => l10n.hayShort(formatHay(shortT)),
    HayPlan(:final leftT) => l10n.hayEnough(formatHay(leftT)),
  };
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
  const _Verdict(this.text, {required this.isShort});

  final String text;
  final bool isShort;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: isShort ? AppColors.warnSoft : AppColors.accentSoft,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelLarge!
            .copyWith(color: isShort ? AppColors.warn : AppColors.accent),
      ),
    ),
  );
}
