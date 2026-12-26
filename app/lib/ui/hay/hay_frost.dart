import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../l10n/app_localizations.dart';
import '../animal/choice.dart';
import '../animal/saving.dart';
import '../common/app_card.dart';
import '../common/numbers.dart';
import 'large_text.dart';

/// The addition for frost. It is saved at once and acts from today until 0 is
/// chosen.
class HayFrost extends ConsumerStatefulWidget {
  const HayFrost({super.key, required this.percent});

  final int percent;

  @override
  ConsumerState<HayFrost> createState() => _HayFrostState();
}

class _HayFrostState extends ConsumerState<HayFrost> with Saving {
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final rows = hasLargeText(context)
        ? const [
            [0, 10],
            [20, 30],
          ]
        : const [
            [0, 10, 20, 30],
          ];
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Text(l10n.fieldFrost, style: text.titleMedium),
          for (final percents in rows)
            Choice(
              options: {
                for (final percent in percents)
                  percent: l10n.valuePercent(formatNumber(percent)),
              },
              chosen: widget.percent,
              onChosen: (percent) => save(
                () => ref.read(hayRepositoryProvider).setFrostPercent(percent),
              ),
            ),
          Text(l10n.fieldFrostHint, style: text.bodySmall),
        ],
      ),
    );
  }
}
