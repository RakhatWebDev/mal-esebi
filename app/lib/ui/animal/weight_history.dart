import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/models/models.dart';
import '../../l10n/app_localizations.dart';
import '../common/app_card.dart';
import '../common/confirm_dialog.dart';
import '../common/saving.dart';
import '../common/theme.dart';
import '../common/toast.dart';
import 'weight_chart.dart';
import 'weight_texts.dart';

/// The chart and the list of all weighings of one animal.
class WeightHistory extends StatelessWidget {
  const WeightHistory(this.history, {super.key});

  /// Newest first, not empty.
  final List<Weighing> history;

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Text(
          AppLocalizations.of(context).weightHistory,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        if (history.first.date != history.last.date) WeightChart(history),
        for (final weighing in history)
          _Row(weighing, key: ValueKey(weighing.id)),
      ],
    ),
  );
}

class _Row extends ConsumerWidget {
  const _Row(this.weighing, {super.key});

  final Weighing weighing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      child: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(
          spacing: 8,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(weightKg(l10n, weighing), style: text.titleMedium),
                  if (weightRange(l10n, weighing) case final range?)
                    Text(range, style: text.bodySmall),
                  Text(weightOrigin(l10n, weighing), style: text.bodySmall),
                ],
              ),
            ),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: AppColors.danger),
              onPressed: () => _delete(context, ref),
              child: Text(l10n.weightDelete),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    // The row is gone once the weighing is deleted.
    final weighings = ref.read(weighingRepositoryProvider);
    final page = Navigator.of(context).context;
    final sure = await confirm(
      context,
      question: l10n.deleteConfirm,
      action: l10n.weightDelete,
    );
    if (!sure || !page.mounted) return;
    await saveOrTell(page, () async {
      await weighings.delete(weighing.id);
      if (page.mounted) showToast(page, l10n.doneDeleted);
    });
  }
}
