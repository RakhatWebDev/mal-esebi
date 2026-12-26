import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/export/phone_files.dart';
import '../../data/import/herd_list_columns.dart';
import '../../data/import/herd_list_file.dart';
import '../../data/import/herd_list_loader.dart';
import '../../data/import/herd_list_plan.dart';
import '../../data/providers.dart';
import '../../data/repositories/animal_repository.dart';
import '../../domain/models/models.dart';
import '../../l10n/app_localizations.dart';
import '../animal/choice.dart';
import '../common/app_card.dart';
import '../common/clock.dart';
import '../common/farm_data.dart';
import '../common/theme.dart';
import '../common/toast.dart';
import '../herd/herd_view.dart';
import '../shell/app_page.dart';
import '../shell/router.dart';
import 'choose_dialog.dart';
import 'herd_list_table.dart';

/// Opens «Загрузить список» over the section that is open.
void openHerdList(BuildContext context) => Navigator.push(
  context,
  MaterialPageRoute<void>(builder: (_) => const HerdListScreen()),
);

final _leftProvider = StreamProvider<List<HerdEntry>>(
  (ref) => ref.watch(animalRepositoryProvider).watchLeft(),
);

/// The columns that a person has corrected, by how the table looks in the file.
///
/// The same file is loaded again after its errors are corrected. If its tags
/// came from another column then, the whole herd would be added once more.
final _correctedProvider = Provider((_) => <String, ListColumns>{});

/// Loads the herd from a file: the file, its columns, what will be done, and
/// the loading itself, all on one page.
class HerdListScreen extends ConsumerStatefulWidget {
  const HerdListScreen({super.key});

  @override
  ConsumerState<HerdListScreen> createState() => _HerdListScreenState();
}

/// Not a ready text: the language can be changed while it is shown.
typedef _Message = String Function(AppLocalizations l10n);

typedef _Sheet = ({String name, ListColumns table});

class _HerdListScreenState extends ConsumerState<HerdListScreen> {
  bool _isReading = false;

  /// Why there is no list to show.
  _Message? _problem;

  /// Empty until a file is read.
  List<_Sheet> _sheets = const [];
  int _sheet = 0;

  /// What the person said about the whole sheet.
  Species? _species;

  /// How many animals are saved. Null when nothing is being loaded.
  ({int done, int total})? _progress;

  HerdListPlan? _plan;
  Object? _planOf;

  Future<void> _choose() async {
    try {
      // Some browsers never tell that no file was chosen: the button stays on.
      final file = await ref.read(phoneFilesProvider).choose();
      if (file == null || !mounted || _isReading || _progress != null) return;
      setState(() {
        _isReading = true;
        _problem = null;
        _sheets = const [];
      });
      // Reading holds the screen a little, so first show that it has begun.
      await WidgetsBinding.instance.endOfFrame;
      final sheets = await _read(file);
      if (!mounted) return;
      setState(() {
        _sheets = sheets;
        _species = null;
        // The first one of those that are recognized best.
        _sheet = sheets.indexed.reduce((best, other) {
          final (_, (name: _, :table)) = best;
          final (_, (name: _, table: otherTable)) = other;
          return otherTable.fields.length > table.fields.length ? other : best;
        }).$1;
      });
    } catch (error, stack) {
      if (error is! UnreadableListException) {
        FlutterError.reportError(
          FlutterErrorDetails(exception: error, stack: stack),
        );
      }
      if (mounted) {
        setState(() {
          _sheets = const [];
          _problem = (l10n) => l10n.errorImportFile;
        });
      }
    } finally {
      if (mounted) setState(() => _isReading = false);
    }
  }

  /// The sheets with rows under the names of the columns.
  Future<List<_Sheet>> _read(Uint8List file) async {
    final sheets = [
      for (final ListSheet(:name, :rows) in await readHerdList(file))
        if (findColumns(rows) case final table when table.animals.isNotEmpty)
          (name: name, table: _asCorrected(table)),
    ];
    if (sheets.isEmpty) throw const UnreadableListException('no animals');
    return sheets;
  }

  static String _lookOf(ListColumns table) => '${table.names} ${table.columns}';

  ListColumns _asCorrected(ListColumns table) {
    final corrected = ref.read(_correctedProvider)[_lookOf(table)];
    return corrected != null && _isSame(table, corrected)
        ? table.withColumnsOf(corrected)
        : table;
  }

  /// Whether [table] is the [corrected] one after some changes in the file, not
  /// another one that looks like it.
  static bool _isSame(ListColumns table, ListColumns corrected) {
    if (table.names.isNotEmpty) return true;
    final rows = {for (final row in corrected.animals) '${row.cells}'};
    final known = table.animals.where((row) => rows.contains('${row.cells}'));
    return known.length * 2 >= table.animals.length;
  }

  void _correct(ListColumns table) {
    ref.read(_correctedProvider)[_lookOf(table)] = table;
    setState(() {
      _sheets = [
        for (final (index, sheet) in _sheets.indexed)
          index == _sheet ? (name: sheet.name, table: table) : sheet,
      ];
    });
  }

  Future<void> _chooseSheet() async {
    final choice = await chooseFrom<int>(
      context,
      title: AppLocalizations.of(context).importSheet,
      options: {
        for (final (index, sheet) in _sheets.indexed) index: sheet.name,
      },
      chosen: _sheet,
    );
    if (choice == null || !mounted || choice.value == _sheet) return;
    setState(() {
      _sheet = choice.value;
      // Cows and sheep are often on sheets of their own.
      _species = null;
    });
  }

  Future<void> _load(HerdListPlan plan) async {
    if (_progress != null) return;
    final animals = ref.read(animalRepositoryProvider);
    // It stays when the person leaves this screen, but the loading goes on.
    final outside = Navigator.of(context).context;
    void tell(_Message message) {
      if (!outside.mounted) return;
      showToast(outside, message(AppLocalizations.of(outside)));
    }

    final total = plan.completed.length + plan.added.length;
    void show(int done) {
      if (mounted) setState(() => _progress = (done: done, total: total));
    }

    _problem = null;
    show(0);
    try {
      final (:added, :updated) = await loadHerdList(
        animals,
        plan,
        onProgress: show,
      );
      tell((l10n) => l10n.doneImported(added, updated));
      if (mounted) _close();
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
      if (!mounted || !_isSeen) tell((l10n) => l10n.importStopped);
      if (!mounted) return;
      // The table stays, so the next try has the same columns.
      setState(() {
        _progress = null;
        _problem = (l10n) => l10n.importStopped;
      });
    }
  }

  /// False when the person went on to another section.
  bool get _isSeen => TickerMode.valuesOf(context).enabled;

  void _close() {
    final route = ModalRoute.of(context)!;
    // The person is just closing it.
    if (!route.isActive) return;
    final router = GoRouter.of(context);
    if (_isSeen) {
      ref.read(herdViewProvider.notifier).show();
      Router.neglect(context, () => router.go(Routes.herd));
    }
    if (route.isCurrent) {
      Navigator.pop(context);
    } else {
      // There is a form over it, perhaps half filled in.
      Navigator.removeRoute(context, route);
    }
  }

  /// The plan for the table as it is now: the herd can change meanwhile.
  HerdListPlan? _planFor(ListColumns table) {
    final herd = ref.watch(herdProvider).value;
    final left = ref.watch(_leftProvider).value;
    final today = ref.watch(todayProvider);
    if (herd == null || left == null) return null;
    final planOf = (table, herd, left, _species, today);
    if (planOf != _planOf) {
      _planOf = planOf;
      _plan = planHerdList(
        table,
        herd: herd,
        left: left,
        species: _species,
        today: today,
      );
    }
    return _plan;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: AppPage(
        title: l10n.importTitle,
        backLabel: l10n.back,
        slivers: [
          if (_progress case (:final done, :final total))
            SliverToBoxAdapter(
              child: _Progress(done: done, total: total),
            )
          else ...[
            SliverToBoxAdapter(child: _fileFields(l10n)),
            if (_sheets.isNotEmpty) ..._list(l10n, _sheets[_sheet].table),
          ],
        ],
      ),
    );
  }

  Widget _fileFields(AppLocalizations l10n) {
    final text = Theme.of(context).textTheme;
    final button = (_sheets.isEmpty ? FilledButton.icon : OutlinedButton.icon)(
      onPressed: _isReading ? null : _choose,
      icon: const Icon(Icons.upload_file),
      label: Text(_isReading ? l10n.exportWait : l10n.importChoose),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Text(l10n.importHint, style: text.bodySmall),
        button,
        if (_problem case final problem?)
          Semantics(
            liveRegion: true,
            child: Text(
              problem(l10n),
              style: text.bodyMedium!.copyWith(color: AppColors.danger),
            ),
          ),
      ],
    );
  }

  List<Widget> _list(AppLocalizations l10n, ListColumns table) {
    final text = Theme.of(context).textTheme;
    final fields = table.fields;
    final missing =
        !fields.containsKey(ListField.tag) &&
            !fields.containsKey(ListField.inzh)
        ? l10n.errorImportNumber
        : !fields.containsKey(ListField.sex)
        ? l10n.errorImportSex
        : null;
    final asksSpecies = missing == null && needsSpecies(table);
    final plan = missing != null || asksSpecies && _species == null
        ? null
        : _planFor(table);
    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.only(top: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Semantics(
                header: true,
                child: Text(l10n.importColumns, style: text.titleLarge),
              ),
              if (_sheets.length > 1)
                _SheetButton(name: _sheets[_sheet].name, onTap: _chooseSheet),
              Text(l10n.importColumnsHint, style: text.bodySmall),
              HerdListTable(
                key: ValueKey(_sheet),
                table: table,
                onChanged: _correct,
              ),
              if (missing != null)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    missing,
                    style: text.labelLarge!.copyWith(color: AppColors.danger),
                  ),
                ),
              if (asksSpecies) ...[
                Text(l10n.importSpecies, style: text.labelLarge),
                Choice<Species?>(
                  options: {
                    for (final species in Species.values)
                      species: l10n.species(species.code),
                  },
                  chosen: _species,
                  onChosen: (species) => setState(() => _species = species),
                ),
              ],
              if (plan != null) ...[
                _Summary(plan),
                if (plan.added.isNotEmpty || plan.completed.isNotEmpty)
                  FilledButton(
                    onPressed: () => _load(plan),
                    child: Text(l10n.importSubmit),
                  ),
                if (plan.errors.isNotEmpty)
                  Text(l10n.importErrorsHint, style: text.bodySmall),
              ],
            ],
          ),
        ),
      ),
      if (plan != null && plan.errors.isNotEmpty) _Errors(plan.errors),
    ];
  }
}

class _SheetButton extends StatelessWidget {
  const _SheetButton({required this.name, required this.onTap});

  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 6,
    children: [
      Text(
        AppLocalizations.of(context).importSheet,
        style: Theme.of(context).textTheme.bodySmall,
      ),
      OutlinedButton(
        onPressed: onTap,
        child: Row(
          children: [
            Expanded(
              child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
            const Icon(Icons.arrow_drop_down),
          ],
        ),
      ),
    ],
  );
}

/// How many animals will be added, completed and left out.
class _Summary extends StatelessWidget {
  const _Summary(this.plan);

  final HerdListPlan plan;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final style = Theme.of(context).textTheme.titleMedium!;
    final HerdListPlan(:added, :completed, :same, :left, :errors) = plan;
    final isNothing =
        added.isEmpty &&
        completed.isEmpty &&
        left == 0 &&
        errors.isEmpty &&
        same > 0;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 6,
        children: isNothing
            ? [Text(l10n.importNothing, style: style)]
            : [
                Text(l10n.importNew(added.length), style: style),
                if (completed.isNotEmpty)
                  Text(l10n.importUpdate(completed.length), style: style),
                if (same > 0) Text(l10n.importSame(same)),
                if (left > 0) Text(l10n.importLeft(left)),
                if (errors.isNotEmpty)
                  Text(
                    l10n.importErrors(errors.length),
                    style: style.copyWith(color: AppColors.danger),
                  ),
              ],
      ),
    );
  }
}

/// Built as it is scrolled: a list can have an error in every row.
class _Errors extends StatelessWidget {
  const _Errors(this.errors);

  final List<({int row, RowError error})> errors;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SliverPadding(
      padding: const EdgeInsets.only(top: 12),
      sliver: DecoratedSliver(
        decoration: BoxDecoration(
          color: AppColors.card,
          border: Border.all(color: AppColors.line),
          borderRadius: BorderRadius.circular(16),
        ),
        sliver: SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          sliver: SliverList.builder(
            itemCount: errors.length,
            itemBuilder: (_, index) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                l10n.importRowError(
                  errors[index].error.name,
                  errors[index].row,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.done, required this.total});

  final int done;
  final int total;

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Text(
          AppLocalizations.of(context).importProgress(done, total),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        LinearProgressIndicator(
          value: done / total,
          minHeight: 8,
          borderRadius: BorderRadius.circular(4),
          color: AppColors.accent,
          backgroundColor: AppColors.quiet,
        ),
      ],
    ),
  );
}
