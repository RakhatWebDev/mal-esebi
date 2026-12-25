import 'package:material_ui/material_ui.dart';

import '../../domain/herd.dart';
import '../../l10n/app_localizations.dart';
import '../common/app_card.dart';
import '../common/numbers.dart';

/// How many animals there are, in total and by group.
class HeadCounts extends StatelessWidget {
  const HeadCounts(this.counts, {super.key});

  final HerdCounts counts;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return AppCard(
      child: Column(
        spacing: 6,
        children: [
          _line(l10n.todayTotal, counts.total, text.bodyLarge, text.titleLarge),
          for (final MapEntry(key: group, value: heads)
              in counts.byGroup.entries)
            if (heads > 0)
              _line(
                l10n.groupPlural(group.code),
                heads,
                text.bodySmall,
                text.titleSmall,
              ),
        ],
      ),
    );
  }

  Widget _line(
    String name,
    int heads,
    TextStyle? nameStyle,
    TextStyle? style,
  ) => MergeSemantics(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      spacing: 12,
      children: [
        Expanded(child: Text(name, style: nameStyle)),
        Text(formatNumber(heads), style: style),
      ],
    ),
  );
}
