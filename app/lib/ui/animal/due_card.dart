import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/models/models.dart';
import '../../l10n/app_localizations.dart';
import '../add/new_calf.dart';
import '../common/app_card.dart';
import '../common/clock.dart';
import '../common/saving.dart';
import '../common/theme.dart';
import '../common/toast.dart';
import '../shell/router.dart';
import 'dates.dart';
import 'month_dialog.dart';

/// The month in which a female is expected to give birth, and a button for when
/// she has.
class DueCard extends ConsumerStatefulWidget {
  const DueCard(this.animal, {super.key});

  final Animal animal;

  @override
  ConsumerState<DueCard> createState() => _DueCardState();
}

class _DueCardState extends ConsumerState<DueCard> with Saving {
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final due = widget.animal.dueDate;
    final month = ref.watch(todayProvider).firstOfMonth;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.dueLabel(widget.animal.species.code),
                  style: due == null ? text.titleMedium : text.bodySmall,
                ),
                if (due != null)
                  Text(
                    formatMonth(due, l10n.localeName),
                    style: text.titleLarge,
                  ),
                if (due != null && due < month)
                  Text(
                    l10n.duePast,
                    style: text.bodyMedium!.copyWith(color: AppColors.warn),
                  ),
              ],
            ),
          ),
          OutlinedButton(
            onPressed: () => save(_choose),
            child: Text(l10n.dueChoose, textAlign: TextAlign.center),
          ),
          // Also when nobody expected it, and after the first of twins.
          OutlinedButton(
            onPressed: _addYoung,
            child: Text(
              l10n.dueAddYoung(widget.animal.species.code),
              textAlign: TextAlign.center,
            ),
          ),
          if (due != null)
            TextButton(
              onPressed: () => save(() => _set(null)),
              child: Text(l10n.dueNone, textAlign: TextAlign.center),
            ),
        ],
      ),
    );
  }

  void _addYoung() {
    ref.read(newCalfProvider.notifier).send(widget.animal);
    // As the bottom bar does it: a browser remembers only the open section.
    Router.neglect(context, () => context.go(Routes.add));
  }

  Future<void> _choose() async {
    final month = await chooseCalvingMonth(
      context,
      today: ref.read(todayProvider),
      chosen: widget.animal.dueDate,
      species: widget.animal.species,
    );
    if (month != null && mounted) await _set(month);
  }

  Future<void> _set(CalendarDate? month) async {
    final l10n = AppLocalizations.of(context);
    final animal = widget.animal;
    await ref.read(animalRepositoryProvider).setDueDate(animal.id, month);
    if (!mounted) return;
    showToast(
      context,
      month == null
          ? l10n.doneSaved
          : l10n.doneDue(animal.tag, formatMonth(month, l10n.localeName)),
    );
  }
}
