import 'package:material_ui/material_ui.dart';

import '../../data/import/herd_list_columns.dart';
import '../../data/import/herd_list_values.dart';
import '../../l10n/app_localizations.dart';
import '../common/theme.dart';
import 'choose_dialog.dart';

/// The first rows of a list, and over every column what will be loaded from it.
/// The person can press it and choose another field.
class HerdListTable extends StatefulWidget {
  const HerdListTable({
    super.key,
    required this.table,
    required this.onChanged,
  });

  final ListColumns table;
  final ValueChanged<ListColumns> onChanged;

  @override
  State<HerdListTable> createState() => _HerdListTableState();
}

class _HerdListTableState extends State<HerdListTable> {
  static const _shownRows = 5;

  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _choose(int column, ListField? field) async {
    final l10n = AppLocalizations.of(context);
    final choice = await chooseFrom<ListField?>(
      context,
      title: widget.table.names[column] ?? '',
      options: {
        for (final field in [...ListField.values, null])
          field: _fieldName(l10n, field),
      },
      chosen: field,
    );
    if (choice == null || !mounted) return;
    widget.onChanged(widget.table.withField(column, choice.value));
  }

  @override
  Widget build(BuildContext context) {
    final table = widget.table;
    final columns = table.columns;
    final fields = {
      for (final MapEntry(key: field, value: column) in table.fields.entries)
        column: field,
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.card,
        border: Border.all(color: AppColors.line),
        borderRadius: BorderRadius.circular(16),
      ),
      // A bar that is always seen tells that there are more columns. It keeps
      // off the bottom bar of the app, which is not over this table.
      child: MediaQuery.removePadding(
        context: context,
        removeLeft: true,
        removeTop: true,
        removeRight: true,
        removeBottom: true,
        child: Scrollbar(
          controller: _scroll,
          thumbVisibility: true,
          child: SingleChildScrollView(
            controller: _scroll,
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 14),
            child: Table(
              defaultColumnWidth: const IntrinsicColumnWidth(),
              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
              children: [
                TableRow(
                  children: [
                    const SizedBox(),
                    for (final column in columns)
                      _FieldButton(
                        key: ValueKey(('column', column)),
                        field: fields[column],
                        onTap: () => _choose(column, fields[column]),
                      ),
                  ],
                ),
                if (table.names.isNotEmpty)
                  TableRow(
                    children: [
                      const SizedBox(),
                      for (final column in columns)
                        _Cell(table.names[column] ?? '', isQuiet: true),
                    ],
                  ),
                for (final row in table.animals.take(_shownRows))
                  TableRow(
                    decoration: const BoxDecoration(
                      border: Border(top: BorderSide(color: AppColors.line)),
                    ),
                    children: [
                      _Cell('${row.number}', isQuiet: true),
                      for (final column in columns)
                        _Cell(textOf(row.cells[column])),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _fieldName(AppLocalizations l10n, ListField? field) => switch (field) {
  ListField.birthApprox => l10n.exportColumn('approx'),
  ListField.left => l10n.exportColumn('left'),
  _ => l10n.importColumn(switch (field) {
    ListField.tag => 'tag',
    ListField.inzh => 'inzh',
    ListField.species => 'species',
    ListField.sex => 'sex',
    ListField.birthDate => 'birth_date',
    ListField.mother => 'mother_tag',
    ListField.sire => 'sire_tag',
    ListField.registered => 'registered_date',
    ListField.purchase => 'purchase_date',
    _ => 'other',
  }),
};

class _FieldButton extends StatelessWidget {
  const _FieldButton({super.key, required this.field, required this.onTap});

  final ListField? field;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = field == null ? AppColors.muted : AppColors.accent;
    return TableCell(
      child: Semantics(
        button: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
            padding: const EdgeInsets.only(left: 8),
            child: Row(
              children: [
                Text(
                  _fieldName(AppLocalizations.of(context), field),
                  style: Theme.of(context).textTheme.labelLarge!
                      .copyWith(color: color),
                ),
                Icon(Icons.arrow_drop_down, color: color),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell(this.text, {this.isQuiet = false});

  final String text;
  final bool isQuiet;

  @override
  Widget build(BuildContext context) {
    final styles = Theme.of(context).textTheme;
    // Without [TableCell] a screen reader is told a wrong place of the text in
    // the first column.
    return TableCell(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 200),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Align(
          alignment: Alignment.centerLeft,
          widthFactor: 1,
          heightFactor: 1,
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: isQuiet ? styles.bodySmall : styles.bodyMedium,
          ),
        ),
      ),
    );
  }
}
