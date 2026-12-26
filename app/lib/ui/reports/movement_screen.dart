import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models/models.dart';
import '../../l10n/app_localizations.dart';
import '../animal/dates.dart';
import '../common/app_card.dart';
import '../common/clock.dart';
import '../common/farm_data.dart';
import '../shell/app_page.dart';
import 'calving_plan.dart';
import 'movement_report.dart';
import 'share_report.dart';

/// «Движение за месяц»: how many were at the beginning of a month, who came,
/// who left and how many were at its end.
class MovementScreen extends ConsumerStatefulWidget {
  const MovementScreen({super.key});

  @override
  ConsumerState<MovementScreen> createState() => _MovementScreenState();
}

class _MovementScreenState extends ConsumerState<MovementScreen> {
  /// Null is the current month, also after its last midnight.
  CalendarDate? _month;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final herd = ref.watch(herdProvider).value;
    final left = ref.watch(leftHerdProvider).value;
    final current = ref.watch(todayProvider).firstOfMonth;
    final month = _month ?? current;
    return AppPage(
      title: l10n.movementTitle,
      backLabel: l10n.animalBackToHerd,
      slivers: [
        if (herd != null && left != null)
          _list(
            l10n,
            month,
            speciesMovements(month, herd: herd, left: left),
            isCurrent: month >= current,
          ),
      ],
    );
  }

  Widget _list(
    AppLocalizations l10n,
    CalendarDate month,
    List<SpeciesMovement> movements, {
    required bool isCurrent,
  }) => CardList(
    children: [
      Row(
        children: [
          IconButton(
            tooltip: l10n.monthPrevious,
            onPressed: () => setState(
              () => _month = month.firstOfMonth.addDays(-1).firstOfMonth,
            ),
            icon: const Icon(Icons.chevron_left, size: 32),
          ),
          Expanded(
            child: Semantics(
              liveRegion: true,
              // «желтоқсан» in large letters does not fit on a small phone.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  formatMonth(month, l10n.localeName),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: l10n.monthNext,
            onPressed: isCurrent
                ? null
                : () => setState(
                    () => _month = month.firstOfMonth.addDays(31).firstOfMonth,
                  ),
            icon: const Icon(Icons.chevron_right, size: 32),
          ),
        ],
      ),
      if (movements.isEmpty)
        Text(
          l10n.movementEmpty,
          style: Theme.of(context).textTheme.bodySmall,
          textAlign: TextAlign.center,
        ),
      for (final movement in movements)
        // The lists of another month are closed.
        _Species(movement, key: ValueKey((month, movement.species))),
      if (movements.any((one) => hasChanged(one.movement)))
        ShareReport(
          // A table that is ready to be sent is of its month.
          key: ValueKey(month),
          title: l10n.movementTitle,
          text: () => movementText(l10n, month, movements),
          table: () => movementTable(l10n, month, movements),
          fileName:
              'mal-esebi-movement-${'$month'.substring(0, 'yyyy-mm'.length)}',
        ),
    ],
  );
}

class _Species extends StatelessWidget {
  const _Species(this.species, {super.key});

  final SpeciesMovement species;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final movement = species.movement;
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
            child: Semantics(
              header: true,
              child: Text(
                speciesTitle(l10n, species.species),
                style: text.titleLarge,
              ),
            ),
          ),
          _Row('start', movement.start, isTotal: true),
          if (hasChanged(movement))
            for (final change in changesOf(movement))
              _Change(change, key: ValueKey(change.code))
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Text(l10n.movementEmpty, style: text.bodySmall),
            ),
          _Row('end', movement.end, isTotal: true),
        ],
      ),
    );
  }
}

/// The number of heads. Opens into the list of the animals when there are any.
class _Change extends StatelessWidget {
  const _Change(this.change, {super.key});

  final MovementChange change;

  @override
  Widget build(BuildContext context) {
    final animals = change.animals;
    if (animals.isEmpty) return _Row(change.code, 0);
    final l10n = AppLocalizations.of(context);
    return ExpansionTile(
      tilePadding: const EdgeInsets.symmetric(horizontal: 14),
      childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
      expandedAlignment: AlignmentDirectional.centerStart,
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      shape: const Border(),
      title: _Numbers(change.code, animals.length),
      children: [
        for (final animal in animals)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Text(changeText(l10n, animal, change)),
          ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.code, this.count, {this.isTotal = false});

  final String code;
  final int count;
  final bool isTotal;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    child: MergeSemantics(child: _Numbers(code, count, isTotal: isTotal)),
  );
}

class _Numbers extends StatelessWidget {
  const _Numbers(this.code, this.count, {this.isTotal = false});

  final String code;
  final int count;
  final bool isTotal;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final style = isTotal
        ? text.titleMedium
        : count == 0
        ? text.bodySmall
        : text.labelLarge;
    // In large letters the number goes under the name.
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: 12,
      children: [
        Text(l10n.movementRow(code), style: style),
        Text(l10n.valueHeads(count), style: style),
      ],
    );
  }
}
