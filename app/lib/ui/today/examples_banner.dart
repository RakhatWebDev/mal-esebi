import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../l10n/app_localizations.dart';
import '../common/confirm_dialog.dart';
import '../common/saving.dart';
import '../common/theme.dart';
import '../common/toast.dart';

/// Offers to delete the example animals.
class ExamplesBanner extends ConsumerWidget {
  const ExamplesBanner(this.count, {super.key});

  final int count;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.warnSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            Text(
              l10n.todayExamples(count),
              style: Theme.of(context).textTheme.labelLarge!
                  .copyWith(color: AppColors.warn),
            ),
            OutlinedButton(
              onPressed: () => _delete(context, ref),
              child: Text(l10n.todayExamplesDelete),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final animals = ref.read(animalRepositoryProvider);
    // The banner itself goes away together with the examples.
    final navigator = Navigator.of(context);
    final sure = await confirm(
      context,
      question: l10n.deleteConfirm,
      action: l10n.todayExamplesDelete,
    );
    if (!sure) return;
    if (!navigator.mounted) return;
    await saveOrTell(navigator.context, () async {
      await animals.deleteExamples();
      if (navigator.mounted) showToast(navigator.context, l10n.doneDeleted);
    });
  }
}
