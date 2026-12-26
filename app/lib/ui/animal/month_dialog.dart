import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../domain/models/models.dart';
import '../../l10n/app_localizations.dart';
import '../common/theme.dart';
import 'dates.dart';

/// Asks for the month of an expected calving. Null when none was chosen.
///
/// Offers the months of one pregnancy from [today], for cows also when the
/// [species] is not known.
Future<CalendarDate?> chooseCalvingMonth(
  BuildContext context, {
  required CalendarDate today,
  CalendarDate? chosen,
  Species species = Species.cattle,
}) {
  // The keyboard would cover the months and come back after them.
  FocusScope.of(context).unfocus();
  final count = switch (species) {
    Species.cattle => 10,
    Species.sheep => 6,
  };
  return showDialog<CalendarDate>(
    context: context,
    builder: (context) {
      final l10n = AppLocalizations.of(context);
      const edge = EdgeInsets.all(16);
      final width = MediaQuery.sizeOf(context).width - 2 * 16;
      final columns = _MonthButton.fitsHalf(context, min(width, 400) - 2 * 20)
          ? 2
          : 1;
      return Dialog(
        insetPadding: edge,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                Text(
                  l10n.dueChoose,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                for (var i = 0; i < count; i += columns)
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 8,
                      children: [
                        for (final month in [
                          for (var j = i; j < i + columns; j++)
                            _monthAfter(today, j),
                        ])
                          Expanded(
                            child: _MonthButton(
                              month,
                              isChosen: month == chosen?.firstOfMonth,
                            ),
                          ),
                      ],
                    ),
                  ),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(l10n.cancel),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

CalendarDate _monthAfter(CalendarDate day, int months) {
  final index = day.year * 12 + day.month - 1 + months;
  return CalendarDate(index ~/ 12, index % 12 + 1, 1);
}

class _MonthButton extends StatelessWidget {
  const _MonthButton(this.month, {required this.isChosen});

  final CalendarDate month;
  final bool isChosen;

  static const _padding = 6.0;

  /// Whether two of them fit side by side into [width] without breaking a word.
  /// «желтоқсан» is the widest one, 93 at the size of 17.
  static bool fitsHalf(BuildContext context, double width) {
    final size = Theme.of(context).textTheme.labelLarge!.fontSize!;
    final widest = MediaQuery.textScalerOf(context).scale(size) * 5.6;
    return (width - 8) / 2 - 2 * _padding >= widest;
  }

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      selected: isChosen,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.all(_padding),
          backgroundColor: isChosen ? AppColors.accentSoft : null,
        ),
        onPressed: () => Navigator.pop(context, month),
        child: Text(
          formatMonth(month, AppLocalizations.of(context).localeName),
          textAlign: TextAlign.center,
        ),
      ),
    ),
  );
}
